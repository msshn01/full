package com.bonanzasoft.sehir.assistant;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.bonanzasoft.sehir.assistant.dto.ChatDtos.Source;
import com.bonanzasoft.sehir.assistant.knowledge.KnowledgeBase;
import com.bonanzasoft.sehir.assistant.knowledge.KnowledgeBase.Mode;
import com.bonanzasoft.sehir.assistant.knowledge.KnowledgeDocs;
import com.bonanzasoft.sehir.assistant.knowledge.KnowledgeDocs.Chunk;
import com.bonanzasoft.sehir.assistant.knowledge.KnowledgeDocs.Doc;
import com.bonanzasoft.sehir.assistant.tools.KnowledgeTools;
import com.bonanzasoft.sehir.assistant.tools.KnowledgeTools.KnowledgeResult;
import java.util.List;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.jdbc.core.JdbcTemplate;

/** Bilgi tabanı: gerçek rag-docs dosyalarıyla, vektör deposu olmadan (anahtar kelime araması). */
class KnowledgeBaseTest {

    private static KnowledgeBase kb;

    @BeforeAll
    @SuppressWarnings("unchecked")
    static void setUp() {
        ObjectProvider<VectorStore> noVector = mock(ObjectProvider.class);
        ObjectProvider<JdbcTemplate> noJdbc = mock(ObjectProvider.class);
        when(noVector.getIfAvailable()).thenReturn(null);
        when(noJdbc.getIfAvailable()).thenReturn(null);
        kb = new KnowledgeBase(noVector, noJdbc, "classpath:rag-docs/*.md", 0.55);
    }

    @Test
    void frontMatterAndSectionsAreParsed() {
        Doc doc = KnowledgeDocs.parse("ornek", """
                ---
                title: Örnek
                source: Test
                url: https://ornek.gov.tr
                updated: 2026-12-14
                ---

                # Örnek

                Giriş metni.

                ## Birinci bölüm
                Bir.

                ## İkinci bölüm
                İki.
                """);

        assertThat(doc.title()).isEqualTo("Örnek");
        assertThat(doc.url()).isEqualTo("https://ornek.gov.tr");
        assertThat(doc.chunks()).extracting(Chunk::section).containsExactly("Örnek", "Birinci bölüm", "İkinci bölüm");
        assertThat(doc.hash()).hasSize(64);
        // İçerik değişince özet değişir (değişiklik takibi)
        assertThat(KnowledgeDocs.parse("ornek", "## A\nbaşka").hash()).isNotEqualTo(doc.hash());
    }

    @Test
    void realDocsAreLoadedWithoutReadme() {
        KnowledgeBase.Status status = kb.status();
        assertThat(status.mode()).isEqualTo(Mode.KEYWORD);
        assertThat(status.documents()).isGreaterThanOrEqualTo(6);
        assertThat(status.chunks()).isGreaterThan(20);
    }

    @Test
    void keywordSearchFindsRightSectionEvenWithoutTurkishCharacters() {
        assertThat(kb.search("deprem çantasına ne koymalıyım", 3).get(0).section()).isEqualTo("Deprem çantası");
        assertThat(kb.search("deprem cantasi", 3).get(0).section()).isEqualTo("Deprem çantası");
        // Türkçe ek farkı ("kaldım" / "kalırsanız"): iki enkaz bölümü de ilk sıralarda gelir; asistana 4 parça gider.
        assertThat(kb.search("enkaz altında kaldım ne yapmalıyım", 2)).extracting(Chunk::section)
                .contains("Enkaz altında kalırsanız");
        assertThat(kb.search("gaz kokusu", 4)).extracting(Chunk::text).anyMatch(t -> t.contains("187"));
        assertThat(kb.search("sokak lambası hangi birime gider", 3)).extracting(Chunk::docId).contains("ihbar-birimleri");
        assertThat(kb.search("1939", 3).get(0).docId()).isEqualTo("erzincan-deprem-gercegi");
        assertThat(kb.search("bitcoin fiyatı", 3)).isEmpty();
    }

    @Test
    void toolReturnsResultsAndCollectsSourcesWithDate() {
        KnowledgeTools tools = new KnowledgeTools(kb);

        List<KnowledgeResult> results = tools.searchKnowledge("depremde çök kapan tutun");

        assertThat(results).isNotEmpty();
        assertThat(results.get(0).text()).containsIgnoringCase("çökün");
        Source source = tools.sources().get(0);
        assertThat(source.title()).isEqualTo("Deprem öncesi, sırası ve sonrası yapılacaklar");
        assertThat(source.url()).isEqualTo("https://www.afad.gov.tr");
        assertThat(source.updatedAt()).isEqualTo("14.12.2026");
    }
}
