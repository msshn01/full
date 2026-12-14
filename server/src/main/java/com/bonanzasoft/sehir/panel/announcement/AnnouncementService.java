package com.bonanzasoft.sehir.panel.announcement;

import com.bonanzasoft.sehir.common.citymode.CityModeService;
import com.bonanzasoft.sehir.common.push.PushService;
import java.util.List;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;

/**
 * Duyurular. Saf servis (HTTP'ye bağlı değil): ana sayfa banner'ı, panel ve asistan aynı veriyi görür.
 */
@Service
public class AnnouncementService {

    public static final int DEFAULT_LIMIT = 20;
    public static final int MAX_LIMIT = 100;

    private static final Logger log = LoggerFactory.getLogger(AnnouncementService.class);

    private final AnnouncementRepository repository;
    private final PushService push;
    private final CityModeService cityMode;

    public AnnouncementService(AnnouncementRepository repository, PushService push, CityModeService cityMode) {
        this.repository = repository;
        this.push = push;
        this.cityMode = cityMode;
    }

    public List<AnnouncementDto> latest(Integer limit) {
        int n = limit == null ? DEFAULT_LIMIT : Math.max(1, Math.min(limit, MAX_LIMIT));
        return repository.findLatest(n);
    }

    /** Duyuruyu kaydeder; WARNING / EMERGENCY ise tüm cihazlara push gönderir. Push hatası yayını bozmaz. */
    public AnnouncementDto publish(String title, String body, AnnouncementLevel level) {
        return publish(title, body, level, null);
    }

    /**
     * Fotoğraflı duyuru. {@code imageUrl} yalnızca bu sunucuya yüklenmiş bir fotoğraf olabilir
     * ({@link AnnouncementImageStore#isOwnUrl}); değilse {@link IllegalArgumentException}.
     */
    public AnnouncementDto publish(String title, String body, AnnouncementLevel level, String imageUrl) {
        String image = imageUrl == null || imageUrl.isBlank() ? null : imageUrl.strip();
        if (image != null && !AnnouncementImageStore.isOwnUrl(image)) {
            throw new IllegalArgumentException("Geçersiz fotoğraf adresi. Fotoğrafı önce panelden yükleyin.");
        }
        AnnouncementLevel lvl = level == null ? AnnouncementLevel.INFO : level;
        AnnouncementDto saved = repository.insert(title.strip(), body.strip(), lvl, image);
        if (lvl.pushes()) {
            try {
                push.broadcast(saved.title(), saved.body(), cityMode.current().mode().name());
            } catch (RuntimeException e) {
                log.warn("Duyuru push gönderilemedi (duyuru kaydedildi): {}", e.toString());
            }
        }
        return saved;
    }
}
