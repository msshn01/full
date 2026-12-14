package com.bonanzasoft.sehir.common.citymode;

import com.bonanzasoft.sehir.common.push.PushService;
import java.time.Instant;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Kriz modunun tek doğruluk kaynağı. Diğer servisler (asistan, triyaj, acil durum)
 * modu buradan okur: {@code cityModeService.current().mode()}
 */
@Service
public class CityModeService {

    public record CityStateDto(CityMode mode, String message, Instant updatedAt) {
        static CityStateDto from(CityState s) {
            return new CityStateDto(s.getMode(), s.getMessage(), s.getUpdatedAt());
        }
    }

    private final CityStateRepository repository;
    private final PushService pushService;

    public CityModeService(CityStateRepository repository, PushService pushService) {
        this.repository = repository;
        this.pushService = pushService;
    }

    @Transactional(readOnly = true)
    public CityStateDto current() {
        return CityStateDto.from(load());
    }

    public boolean isCrisis() {
        return current().mode() == CityMode.CRISIS;
    }

    @Transactional
    public CityStateDto change(CityMode mode, String message) {
        CityState state = load();
        boolean changed = state.getMode() != mode;
        state.update(mode, message);
        CityStateDto dto = CityStateDto.from(repository.save(state));
        if (changed) {
            String title = mode == CityMode.CRISIS ? "KRİZ MODU AKTİF" : "Kriz modu sona erdi";
            pushService.broadcast(title, message == null ? "" : message, mode.name());
        }
        return dto;
    }

    private CityState load() {
        return repository.findById(CityState.SINGLETON_ID)
                .orElseThrow(() -> new IllegalStateException("city_state satırı yok (seed.sql çalıştı mı?)"));
    }
}
