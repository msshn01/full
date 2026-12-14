package com.bonanzasoft.sehir.panel.announcement;

/** Duyuru önemi. WARNING ve EMERGENCY duyuruları tüm cihazlara push olarak da gider. */
public enum AnnouncementLevel {
    INFO,
    WARNING,
    EMERGENCY;

    public boolean pushes() {
        return this != INFO;
    }
}
