package com.bonanzasoft.sehir.panel.twin;

import static org.assertj.core.api.Assertions.*;
import static org.mockito.Mockito.*;
import java.time.*;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.springframework.web.server.ResponseStatusException;
import com.bonanzasoft.sehir.panel.twin.OperationsRules.*;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.*;
import com.bonanzasoft.sehir.panel.twin.TwinDataRepository.ReportRow;

class OperationsRulesTest {
    private static final Instant NOW = Instant.parse("2026-12-14T12:00:00Z");

    @Test void extraBusPreservesDemandAndReducesAccumulatedWait() {
        var result = OperationsRules.forecast(45, 2, 12, 8, 35, 4);
        assertThat(result.timeline()).hasSize(31);
        assertThat(result.demand()).isEqualTo(105);
        assertThat(result.servedWith() + result.waitingWith()).isEqualTo(result.demand());
        assertThat(result.servedWithout() + result.waitingWithout()).isEqualTo(result.demand());
        assertThat(result.passengerMinutesWith()).isLessThan(result.passengerMinutesWithout());
        assertThat(result.timeline()).allSatisfy(p -> {
            assertThat(p.withExtra()).isGreaterThanOrEqualTo(0);
            assertThat(p.withExtra()).isLessThanOrEqualTo(p.withoutExtra());
        });
        var none = OperationsRules.forecast(0, 0, 12, 8, 0, 4);
        assertThat(none.averageWaitWith()).isZero();
        assertThatThrownBy(() -> OperationsRules.forecast(-1,2,12,8,35,4)).isInstanceOf(IllegalArgumentException.class);
    }

    @Test void capacityIsNeverAllocatedTwiceAndUnknownOrStaleCountsAreExcluded() {
        var areas = List.of(new AssemblyDto(1,"A","",39.750,39.490,100),
                new AssemblyDto(2,"B","",39.751,39.490,100),
                new AssemblyDto(3,"C","",39.752,39.490,100),
                new AssemblyDto(4,"Unknown","",39.753,39.490,1000),
                new AssemblyDto(5,"Stale","",39.754,39.490,1000));
        var counts = Map.of(1L,new Occupancy(160,NOW),2L,new Occupancy(150,NOW),
                3L,new Occupancy(20,NOW),5L,new Occupancy(0,NOW.minusSeconds(1801)));
        var result = OperationsRules.assembly(areas,counts,List.of(),NOW);
        assertThat(result.transfers().stream().mapToInt(Transfer::people).sum()).isEqualTo(80);
        assertThat(result.unassigned()).isEqualTo(30);
        assertThat(result.transfers()).allSatisfy(t -> assertThat(t.toId()).isEqualTo(3));
        assertThat(result.areas().get(4).status()).isEqualTo("UNKNOWN");
    }

    @Test void closedRoadCrossingCorridorPreventsTransfer() {
        var areas = List.of(new AssemblyDto(1,"A","",39.75,39.49,100), new AssemblyDto(2,"B","",39.76,39.49,100));
        var road = new RoadDto("closed","closed","primary",List.of(new double[]{39.755,39.48},new double[]{39.755,39.50}),
                RoadCondition.CLOSED,List.of(),TrafficLevel.CLOSED,List.of(),null);
        var result = OperationsRules.assembly(areas,Map.of(1L,new Occupancy(120,NOW),2L,new Occupancy(0,NOW)),List.of(road),NOW);
        assertThat(result.transfers()).isEmpty();
        assertThat(result.unassigned()).isEqualTo(20);
    }

    @Test void incidentsDistinguishRecurrenceFromOneDayBurstAndDoNotChainAcrossTown() {
        var recurring = OperationsRules.incidents(OperationsService.demoReports(NOW), NOW);
        assertThat(recurring).hasSize(1);
        assertThat(recurring.get(0).distinctDays()).isEqualTo(5);
        assertThat(recurring.get(0).openCount()).isEqualTo(3);
        assertThat(recurring.get(0).recurring()).isTrue();
        List<ReportRow> sameDay = new ArrayList<>();
        for (int i=0;i<3;i++) sameDay.add(report(i,39.75 + i*.0001,NOW.minusSeconds(i+1)));
        sameDay.add(report(99,40.0,NOW));
        sameDay.add(report(100,39.75,NOW.minusSeconds(31L*86400)));
        var burst = OperationsRules.incidents(sameDay,NOW);
        assertThat(burst).hasSize(1);
        assertThat(burst.get(0).count()).isEqualTo(3);
        assertThat(burst.get(0).recurring()).isFalse();
    }
    private static ReportRow report(long id,double lat,Instant at) {
        return new ReportRow(id,"IHBAR","SU_KANALIZASYON","",lat,39.49,"",3,"RECEIVED",0,at,at);
    }

    @Test void saltingPrioritizesConfirmedIceAndExcludesClosedRoads() {
        List<RoadDto> roads = new ArrayList<>(OperationsService.demoRoads());
        roads.add(new RoadDto("closed","Hastane kapalı","primary",List.of(),RoadCondition.CLOSED,
                List.of(),TrafficLevel.CLOSED,List.of(),null));
        var result = OperationsRules.salt(roads, OperationsService.demoReports(NOW));
        assertThat(result.get(0).roadId()).isEqualTo("demo-hospital");
        assertThat(result).noneMatch(r -> r.roadId().equals("closed"));
        assertThat(result).allSatisfy(r -> assertThat(r.priority()).isBetween(0,100));
    }

    @Test void approvalIsIdempotentAndNeverDoubleBooksVehicles() {
        var service = new OperationsService(mock(TwinService.class),mock(TwinDataRepository.class),Clock.fixed(NOW,ZoneOffset.UTC));
        var first = service.approve("university",true,"DEMO-01");
        assertThat(service.approve("university",true,"DEMO-01")).isEqualTo(first);
        assertThatThrownBy(() -> service.approve("center",true,"DEMO-01")).isInstanceOf(ResponseStatusException.class);
        service.approve("center",true,"DEMO-02");
        assertThat(service.transit(true).stops().get(2).status()).isEqualTo("NO_VEHICLE");
        assertThatThrownBy(() -> service.approve("hospital",true,"DEMO-02")).isInstanceOf(ResponseStatusException.class);
        assertThat(service.transit(false).stops()).allSatisfy(s -> assertThat(s.status()).isEqualTo("NO_DATA"));
        service.resetDemo();
        assertThat(service.transit(true).buses()).allSatisfy(b -> assertThat(b.assignedStop()).isNull());
    }

    @Test void observationsRejectOldFutureInvalidAndOutOfOrderData() {
        var service = new OperationsService(mock(TwinService.class),mock(TwinDataRepository.class),Clock.fixed(NOW,ZoneOffset.UTC));
        service.observe("university",45,"CAMERA",NOW.minusSeconds(1));
        assertThat(service.transit(false).stops().get(0).waiting()).isEqualTo(45);
        assertThatThrownBy(() -> service.observe("university",40,"CAMERA",NOW.minusSeconds(2))).isInstanceOf(ResponseStatusException.class);
        assertThatThrownBy(() -> service.observe("university",-1,"CAMERA",NOW)).isInstanceOf(ResponseStatusException.class);
        assertThatThrownBy(() -> service.observe("university",1,"CAMERA",NOW.plusSeconds(60))).isInstanceOf(ResponseStatusException.class);
        assertThatThrownBy(() -> service.observe("university",1,"CAMERA",NOW.minusSeconds(121))).isInstanceOf(ResponseStatusException.class);
        service.approve("university",false,"DEMO-01");
        service.observe("university",60,"CAMERA",NOW);
        assertThat(service.transit(false).stops().get(0).waiting()).isEqualTo(45); // frozen comparison
        service.resetObservedSimulation();
        assertThat(service.transit(false).stops().get(0).waiting()).isEqualTo(60);
    }

    @Test void staleFeedBecomesUnknownInsteadOfEmptyAndCannotBeApproved() {
        var instant = new java.util.concurrent.atomic.AtomicReference<>(NOW);
        Clock clock = new Clock() {
            public ZoneId getZone() { return ZoneOffset.UTC; }
            public Clock withZone(ZoneId zone) { return this; }
            public Instant instant() { return instant.get(); }
        };
        var service = new OperationsService(mock(TwinService.class),mock(TwinDataRepository.class),clock);
        service.observe("university",45,"CAMERA",NOW);
        instant.set(NOW.plusSeconds(121));
        assertThat(service.transit(false).stops().get(0).waiting()).isNull();
        assertThat(service.transit(false).stops().get(0).status()).isEqualTo("NO_DATA");
        assertThatThrownBy(() -> service.approve("university",false,"DEMO-01")).isInstanceOf(ResponseStatusException.class);
        assertThat(service.transit(true).stops().get(0).waiting()).isEqualTo(45);
    }

    @Test void closedApproachPreventsSimulatedDispatchEvenWithAnAvailableBus() {
        var twin = mock(TwinService.class);
        var road = new RoadDto("closed","Kapalı bağlantı","primary",
                List.of(new double[]{39.754,39.47},new double[]{39.754,39.51}),
                RoadCondition.CLOSED,List.of(),TrafficLevel.CLOSED,List.of(),null);
        when(twin.publicLayers()).thenReturn(new MapLayers(NOW,"NORMAL",null,List.of(road),List.of(),List.of(),List.of()));
        var service = new OperationsService(twin,mock(TwinDataRepository.class),Clock.fixed(NOW,ZoneOffset.UTC));
        service.observe("university",45,"CAMERA",NOW);
        assertThat(service.transit(false).stops().get(0).status()).isEqualTo("ROAD_BLOCKED");
        assertThatThrownBy(() -> service.approve("university",false,"DEMO-01")).isInstanceOf(ResponseStatusException.class);
        assertThat(service.transit(false).buses()).allSatisfy(b -> assertThat(b.assignedStop()).isNull());
    }
}
