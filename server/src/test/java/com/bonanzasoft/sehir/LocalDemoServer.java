package com.bonanzasoft.sehir;

import java.util.HashMap;
import java.util.Map;
import org.springframework.boot.SpringApplication;

/**
 * Supabase OLMADAN yerel demo sunucusu: bellek içi H2 veritabanı + örnek veri ({@code local-demo-data.sql}).
 * Sunucu kapanınca veri silinir; ekip ortak veriyi görmez. Sadece laptopta paneli / uygulamayı denemek için.
 *
 * <pre>
 * cd server; .\mvnw spring-boot:test-run "-Dspring-boot.run.main-class=com.bonanzasoft.sehir.LocalDemoServer"
 * </pre>
 *
 * Yapay zekâ kapalıdır (asistan yedek cevap verir). Sunum provası için buzlu yollar:
 * {@code "-Dspring-boot.run.arguments=--app.twin.demo-weather=icy"}
 */
public final class LocalDemoServer {

    private LocalDemoServer() {
    }

    public static void main(String[] args) {
        SpringApplication app = new SpringApplication(SehirApplication.class);
        Map<String, Object> props = new HashMap<>();
        props.put("spring.datasource.url",
                "jdbc:h2:mem:demo;MODE=PostgreSQL;DATABASE_TO_LOWER=TRUE;DEFAULT_NULL_ORDERING=HIGH;DB_CLOSE_DELAY=-1");
        props.put("spring.datasource.username", "sa");
        props.put("spring.datasource.password", "");
        props.put("spring.sql.init.mode", "always");
        props.put("spring.sql.init.schema-locations", "classpath:local-demo-data.sql");
        props.put("spring.sql.init.data-locations", "");
        props.put("spring.sql.init.encoding", "UTF-8");
        props.put("spring.jpa.hibernate.ddl-auto", "none");
        props.put("spring.ai.model.chat", "none");
        props.put("spring.ai.model.embedding", "none");
        props.put("spring.ai.vectorstore.type", "none");
        props.put("spring.ai.google.genai.api-key", "unset");
        props.put("spring.ai.google.genai.embedding.api-key", "unset");
        app.setDefaultProperties(props);
        // Varsayılan özellikler .env / application.yml tarafından ezilmesin diye komut satırı olarak da ver
        String[] forced = props.entrySet().stream().map(e -> "--" + e.getKey() + "=" + e.getValue())
                .toArray(String[]::new);
        String[] all = new String[forced.length + args.length];
        System.arraycopy(forced, 0, all, 0, forced.length);
        System.arraycopy(args, 0, all, forced.length, args.length);
        app.run(all);
    }
}
