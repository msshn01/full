package com.bonanzasoft.sehir.common.push;

import com.bonanzasoft.sehir.common.device.DeviceRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;

/** FCM bağlanana kadar yer tutucu: push yerine log yazar. Uygulama zaten 5 sn'de bir modu yokluyor. */
@Service
public class LoggingPushService implements PushService {

    private static final Logger log = LoggerFactory.getLogger(LoggingPushService.class);

    private final DeviceRepository deviceRepository;

    public LoggingPushService(DeviceRepository deviceRepository) {
        this.deviceRepository = deviceRepository;
    }

    @Override
    public void broadcast(String title, String body, String mode) {
        log.info("[PUSH] {} cihaza gönderilecekti: title='{}' body='{}' mode={}",
                deviceRepository.count(), title, body, mode);
    }
}
