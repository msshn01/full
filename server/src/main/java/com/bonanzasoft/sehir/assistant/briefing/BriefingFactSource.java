package com.bonanzasoft.sehir.assistant.briefing;

import java.util.List;

/**
 * Brifinge bilgi sağlayan bileşen. Spring bean'i olarak yazılır, {@link BriefingService} hepsini otomatik toplar.
 * Hata fırlatırsa o kaynak atlanır, brifing yine üretilir.
 *
 * <p>Emircan'ın servisleri gelince örnek:
 * <pre>
 * &#64;Component
 * class WeatherBriefingFacts implements BriefingFactSource {
 *     public List&lt;BriefingFact&gt; facts() {
 *         var w = weatherService.current();
 *         return List.of(new BriefingFact("WEATHER", "Bugün " + w.summary() + ", en yüksek " + w.max() + "°C.",
 *                 "Open-Meteo", 60));
 *     }
 * }
 * </pre>
 */
public interface BriefingFactSource {

    List<BriefingFact> facts();
}
