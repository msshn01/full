package com.bonanzasoft.sehir.panel.announcement;

import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Optional;
import java.util.UUID;
import java.util.regex.Pattern;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

/**
 * Duyuru fotoğrafları. Bulut sunucu olmadığı için laptopta {@code app.uploads-dir/announcements} altında durur.
 * Dosya türü uzantıya değil dosyanın ilk baytlarına bakılarak belirlenir; ad sunucuda rastgele üretilir.
 */
@Component
public class AnnouncementImageStore {

    /** Panelin ve uygulamanın fotoğrafı istediği adresin ön eki. */
    public static final String URL_PREFIX = "/api/announcements/images/";

    private static final Pattern NAME = Pattern.compile("[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\\.(jpg|png|webp|gif)");

    public record StoredImage(byte[] bytes, String contentType) {
    }

    private final Path dir;

    public AnnouncementImageStore(@Value("${app.uploads-dir:uploads}") String uploadsDir) {
        this.dir = Path.of(uploadsDir, "announcements").toAbsolutePath().normalize();
    }

    /** Fotoğrafı kaydeder ve adresini döner (ör. {@code /api/announcements/images/<uuid>.jpg}). */
    public String save(InputStream in) throws IOException {
        byte[] bytes = in.readAllBytes();
        String ext = detectExtension(bytes)
                .orElseThrow(() -> new IllegalArgumentException("Sadece JPEG, PNG, WebP veya GIF fotoğraf yüklenebilir."));
        Files.createDirectories(dir);
        String name = UUID.randomUUID() + "." + ext;
        Files.write(dir.resolve(name), bytes);
        return URL_PREFIX + name;
    }

    public Optional<StoredImage> load(String name) throws IOException {
        if (name == null || !NAME.matcher(name).matches()) {
            return Optional.empty();
        }
        Path file = dir.resolve(name);
        if (!Files.isRegularFile(file)) {
            return Optional.empty();
        }
        String ext = name.substring(name.lastIndexOf('.') + 1);
        return Optional.of(new StoredImage(Files.readAllBytes(file), contentType(ext)));
    }

    /** Yalnızca bu sunucuya yüklenmiş bir fotoğrafın adresi kabul edilir (dış bağlantı değil). */
    public static boolean isOwnUrl(String url) {
        return url != null && url.startsWith(URL_PREFIX) && NAME.matcher(url.substring(URL_PREFIX.length())).matches();
    }

    static Optional<String> detectExtension(byte[] b) {
        if (b.length >= 3 && (b[0] & 0xFF) == 0xFF && (b[1] & 0xFF) == 0xD8 && (b[2] & 0xFF) == 0xFF) {
            return Optional.of("jpg");
        }
        if (b.length >= 8 && (b[0] & 0xFF) == 0x89 && b[1] == 'P' && b[2] == 'N' && b[3] == 'G') {
            return Optional.of("png");
        }
        if (b.length >= 12 && b[0] == 'R' && b[1] == 'I' && b[2] == 'F' && b[3] == 'F'
                && b[8] == 'W' && b[9] == 'E' && b[10] == 'B' && b[11] == 'P') {
            return Optional.of("webp");
        }
        if (b.length >= 6 && b[0] == 'G' && b[1] == 'I' && b[2] == 'F' && b[3] == '8') {
            return Optional.of("gif");
        }
        return Optional.empty();
    }

    private static String contentType(String ext) {
        return switch (ext) {
            case "png" -> "image/png";
            case "webp" -> "image/webp";
            case "gif" -> "image/gif";
            default -> "image/jpeg";
        };
    }
}
