package com.bonanzasoft.sehir.report;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Optional;
import java.util.UUID;
import java.util.regex.Pattern;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

/**
 * İhbar fotoğrafları: {@code app.uploads-dir/reports} (laptopta, repoya girmez). Supabase Storage kurulunca
 * yalnızca bu sınıf değişir. Tür, dosya adına değil ilk baytlara bakılarak belirlenir.
 */
@Component
public class ReportPhotoStore {

    static final String URL_PREFIX = "/api/reports/photos/";
    private static final Pattern NAME = Pattern.compile("[0-9a-f-]{36}\\.(jpg|png|webp)");

    public record Photo(byte[] bytes, String contentType) {
    }

    private final Path dir;

    public ReportPhotoStore(@Value("${app.uploads-dir:uploads}") String uploadsDir) {
        this.dir = Path.of(uploadsDir, "reports").toAbsolutePath().normalize();
    }

    /** @return göreli adres; fotoğraf değilse {@link IllegalArgumentException} */
    public String save(byte[] bytes) throws IOException {
        String ext = extension(bytes);
        if (ext == null) {
            throw new IllegalArgumentException("Sadece JPEG, PNG veya WebP fotoğraf yüklenebilir.");
        }
        Files.createDirectories(dir);
        String name = UUID.randomUUID() + "." + ext;
        Files.write(dir.resolve(name), bytes);
        return URL_PREFIX + name;
    }

    public Optional<Photo> load(String name) throws IOException {
        if (name == null || !NAME.matcher(name).matches() || !Files.isRegularFile(dir.resolve(name))) {
            return Optional.empty();
        }
        String ext = name.substring(name.lastIndexOf('.') + 1);
        return Optional.of(new Photo(Files.readAllBytes(dir.resolve(name)),
                "image/" + (ext.equals("jpg") ? "jpeg" : ext)));
    }

    private static String extension(byte[] b) {
        if (b.length < 12) {
            return null;
        }
        String head = new String(b, 0, 12, StandardCharsets.ISO_8859_1);
        if (head.startsWith("ÿØÿ")) {
            return "jpg";
        }
        if (head.startsWith("\u0089PNG")) {
            return "png";
        }
        return head.startsWith("RIFF") && head.endsWith("WEBP") ? "webp" : null;
    }
}
