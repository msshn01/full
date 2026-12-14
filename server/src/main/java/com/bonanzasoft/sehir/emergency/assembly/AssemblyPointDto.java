package com.bonanzasoft.sehir.emergency.assembly;

/** Toplanma alanı. {@code distanceKm} konum verilmediyse {@code null}. */
public record AssemblyPointDto(long id, String name, String neighborhood, double lat, double lng, Integer capacity,
                              Double distanceKm, String directionsUrl) {
}
