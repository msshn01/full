package com.bonanzasoft.sehir.common.citymode;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;

/** Şehrin anlık modu. Tabloda tek satır vardır (id = 1). */
@Entity
@Table(name = "city_state")
public class CityState {

    public static final int SINGLETON_ID = 1;

    @Id
    private Integer id;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private CityMode mode;

    private String message;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected CityState() {
    }

    public Integer getId() {
        return id;
    }

    public CityMode getMode() {
        return mode;
    }

    public String getMessage() {
        return message;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }

    public void update(CityMode mode, String message) {
        this.mode = mode;
        this.message = message;
        this.updatedAt = Instant.now();
    }
}
