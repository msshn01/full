package com.bonanzasoft.sehir.common.web;

import java.lang.annotation.ElementType;
import java.lang.annotation.Retention;
import java.lang.annotation.RetentionPolicy;
import java.lang.annotation.Target;

/**
 * Panel'e özel uçları işaretler: istek {@code X-Admin-Key} başlığı taşımalı.
 * Örnek: {@code @AdminOnly @PutMapping("/api/city-mode")}
 */
@Target({ElementType.METHOD, ElementType.TYPE})
@Retention(RetentionPolicy.RUNTIME)
public @interface AdminOnly {
}
