package com.bonanzasoft.sehir.common.web;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.method.HandlerMethod;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.web.servlet.HandlerInterceptor;

/** {@link AdminOnly} ile işaretli uçlarda {@code X-Admin-Key} başlığını kontrol eder. */
@Component
public class AdminKeyInterceptor implements HandlerInterceptor {

    private final String adminKey;

    public AdminKeyInterceptor(@Value("${app.admin-key}") String adminKey) {
        this.adminKey = adminKey;
    }

    @Override
    public boolean preHandle(HttpServletRequest request, HttpServletResponse response, Object handler) {
        if (!(handler instanceof HandlerMethod method)) {
            return true;
        }
        boolean adminOnly = method.hasMethodAnnotation(AdminOnly.class)
                || method.getBeanType().isAnnotationPresent(AdminOnly.class);
        if (adminOnly && !adminKey.equals(request.getHeader(Headers.ADMIN_KEY))) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Geçersiz veya eksik X-Admin-Key");
        }
        return true;
    }
}
