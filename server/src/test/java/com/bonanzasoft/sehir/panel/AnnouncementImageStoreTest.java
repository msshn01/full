package com.bonanzasoft.sehir.panel;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.bonanzasoft.sehir.panel.announcement.AnnouncementImageStore;
import java.io.ByteArrayInputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

/** Duyuru fotoğrafı kaydetme: tür baytlardan anlaşılır, ad sunucuda üretilir, dışarıdan dosya adı kabul edilmez. */
class AnnouncementImageStoreTest {

    private static final byte[] PNG = {(byte) 0x89, 'P', 'N', 'G', 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0};

    @TempDir
    Path tmp;

    @Test
    void savesPngAndLoadsItBack() throws Exception {
        AnnouncementImageStore store = new AnnouncementImageStore(tmp.toString());

        String url = store.save(new ByteArrayInputStream(PNG));

        assertThat(url).startsWith(AnnouncementImageStore.URL_PREFIX).endsWith(".png");
        assertThat(AnnouncementImageStore.isOwnUrl(url)).isTrue();
        String name = url.substring(AnnouncementImageStore.URL_PREFIX.length());
        var loaded = store.load(name).orElseThrow();
        assertThat(loaded.contentType()).isEqualTo("image/png");
        assertThat(loaded.bytes()).isEqualTo(PNG);
    }

    @Test
    void rejectsNonImagesAndUnsafeNames() throws Exception {
        AnnouncementImageStore store = new AnnouncementImageStore(tmp.toString());

        assertThatThrownBy(() -> store.save(new ByteArrayInputStream("<script>".getBytes(StandardCharsets.UTF_8))))
                .isInstanceOf(IllegalArgumentException.class);
        assertThat(store.load("../application.yml")).isEmpty();
        assertThat(store.load("123e4567-e89b-12d3-a456-426614174000.jpg")).isEmpty();
    }
}
