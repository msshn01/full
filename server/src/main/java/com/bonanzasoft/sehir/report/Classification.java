package com.bonanzasoft.sehir.report;

import java.util.List;

/**
 * Triyaj sonucu ({@code POST /api/reports/classify} cevabı).
 *
 * @param source MODEL (kendi modelimiz) | LLM (Gemini / yerel model) | RULES (anahtar kelime)
 *               | USER (kullanıcı seçti, yalnızca kayıtlı ihbarda)
 */
public record Classification(ReportCategory category, int urgency, String department, Double confidence,
                             Source source, List<String> reasons) {

    public enum Source { MODEL, LLM, RULES, USER }
}
