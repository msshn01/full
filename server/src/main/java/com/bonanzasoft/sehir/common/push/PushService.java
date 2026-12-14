package com.bonanzasoft.sehir.common.push;

/**
 * Tüm kayıtlı cihazlara push bildirimi gönderir.
 * Şimdilik {@link LoggingPushService} kullanılıyor (sadece log yazar).
 * FCM eklenince: firebase-admin bağımlılığı + FcmPushService (@Primary) yazılır.
 */
public interface PushService {

    /**
     * @param title bildirim başlığı
     * @param body  bildirim metni
     * @param mode  veri alanı olarak gönderilir ("NORMAL" / "CRISIS"); uygulama buna göre ekran açar
     */
    void broadcast(String title, String body, String mode);
}
