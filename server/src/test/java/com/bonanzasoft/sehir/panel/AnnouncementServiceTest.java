package com.bonanzasoft.sehir.panel;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.reset;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.bonanzasoft.sehir.common.citymode.CityMode;
import com.bonanzasoft.sehir.common.citymode.CityModeService;
import com.bonanzasoft.sehir.common.citymode.CityModeService.CityStateDto;
import com.bonanzasoft.sehir.common.push.PushService;
import com.bonanzasoft.sehir.panel.announcement.AnnouncementDto;
import com.bonanzasoft.sehir.panel.announcement.AnnouncementLevel;
import com.bonanzasoft.sehir.panel.announcement.AnnouncementRepository;
import com.bonanzasoft.sehir.panel.announcement.AnnouncementService;
import java.time.Instant;
import java.util.List;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.jdbc.datasource.embedded.EmbeddedDatabase;
import org.springframework.jdbc.datasource.embedded.EmbeddedDatabaseBuilder;
import org.springframework.jdbc.datasource.embedded.EmbeddedDatabaseType;

/** Duyurular, bellek içi H2 (PostgreSQL modu) ile. */
class AnnouncementServiceTest {

    private EmbeddedDatabase db;
    private final PushService push = mock(PushService.class);
    private final CityModeService cityMode = mock(CityModeService.class);
    private AnnouncementService service;

    @BeforeEach
    void setUp() {
        db = new EmbeddedDatabaseBuilder()
                .setType(EmbeddedDatabaseType.H2)
                .generateUniqueName(true)
                .setScriptEncoding("UTF-8")
                .addScript("announcement-test-schema.sql")
                .build();
        reset(push);
        when(cityMode.current()).thenReturn(new CityStateDto(CityMode.NORMAL, null, Instant.now()));
        service = new AnnouncementService(new AnnouncementRepository(new NamedParameterJdbcTemplate(db)), push, cityMode);
    }

    @AfterEach
    void tearDown() {
        db.shutdown();
    }

    @Test
    void publishedAnnouncementIsListedFirstWithTurkishText() {
        service.publish("Eski duyuru", "Metin", AnnouncementLevel.INFO);
        AnnouncementDto saved = service.publish("  Su kesintisi  ", "Fatih mahallesinde 14:00-18:00 arası su yok.", null);

        List<AnnouncementDto> list = service.latest(null);

        assertThat(saved.id()).isPositive();
        assertThat(saved.level()).isEqualTo("INFO");
        assertThat(list).extracting(AnnouncementDto::title).containsExactly("Su kesintisi", "Eski duyuru");
        assertThat(list.get(0).body()).contains("arası");
        assertThat(service.latest(1)).hasSize(1);
        verify(push, never()).broadcast(anyString(), anyString(), anyString());
    }

    @Test
    void warningAndEmergencyArePushedAndPushFailureDoesNotLoseAnnouncement() {
        doThrow(new RuntimeException("FCM yok")).when(push).broadcast(anyString(), anyString(), anyString());

        service.publish("Artçı uyarısı", "Hasarlı binalara girmeyin.", AnnouncementLevel.EMERGENCY);

        verify(push).broadcast("Artçı uyarısı", "Hasarlı binalara girmeyin.", "NORMAL");
        assertThat(service.latest(5)).hasSize(1);
    }

    @Test
    void announcementKeepsOwnImageAndRejectsForeignUrl() {
        String own = "/api/announcements/images/123e4567-e89b-12d3-a456-426614174000.jpg";

        AnnouncementDto saved = service.publish("Yol çalışması", "Ana cadde kapalı.", AnnouncementLevel.INFO, own);

        assertThat(saved.imageUrl()).isEqualTo(own);
        assertThat(service.latest(1).get(0).imageUrl()).isEqualTo(own);
        assertThat(service.publish("Fotoğrafsız", "Metin", null, "  ").imageUrl()).isNull();
        assertThatThrownBy(() -> service.publish("x", "y", null, "https://kotu.example/resim.jpg"))
                .isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> service.publish("x", "y", null, "/api/announcements/images/../../etc/passwd"))
                .isInstanceOf(IllegalArgumentException.class);
    }
}
