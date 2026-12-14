package com.bonanzasoft.sehir.assistant.briefing;

/**
 * Brifinge girecek tek bilgi.
 *
 * @param kind     WEATHER, ROAD, OUTAGE, ANNOUNCEMENT, REPORTS, CITY, EARTHQUAKE... (Flutter ikon seçer)
 * @param text     kısa Türkçe cümle (LLM'e olduğu gibi verilir, ekranda madde olarak da gösterilir)
 * @param source   kaynağın adı (cevapta sources[] olarak döner)
 * @param priority büyük olan önce (0-100); ACİL duyuru 90, hava 60, ihbar özeti 20 gibi
 */
public record BriefingFact(String kind, String text, String source, int priority) {
}
