package com.bonanzasoft.sehir.common.web;

/** Ortak HTTP başlık adları. Controller'larda: {@code @RequestHeader(Headers.DEVICE_ID) String deviceId} */
public final class Headers {

    /** Mobil uygulamanın ilk açılışta ürettiği UUID. Hesap sistemi yerine kullanılır. */
    public static final String DEVICE_ID = "X-Device-Id";

    /** Panel uçları için yönetici anahtarı (ADMIN_KEY ortam değişkeni). */
    public static final String ADMIN_KEY = "X-Admin-Key";

    private Headers() {
    }
}
