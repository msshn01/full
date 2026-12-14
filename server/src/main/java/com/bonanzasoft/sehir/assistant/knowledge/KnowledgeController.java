package com.bonanzasoft.sehir.assistant.knowledge;

import com.bonanzasoft.sehir.assistant.knowledge.KnowledgeBase.Status;
import com.bonanzasoft.sehir.common.web.AdminOnly;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Panel: bilgi tabanının durumu ve elle güncelleme. */
@RestController
@RequestMapping("/api/assistant/knowledge")
public class KnowledgeController {

    private final KnowledgeBase knowledgeBase;

    public KnowledgeController(KnowledgeBase knowledgeBase) {
        this.knowledgeBase = knowledgeBase;
    }

    /** { mode: VECTOR | KEYWORD, documents, chunks, lastSync, lastSyncResult } */
    @AdminOnly
    @GetMapping
    public Status status() {
        return knowledgeBase.status();
    }

    /** Dokümanları yeniden okur; vektör deposunda sadece değişenleri günceller. */
    @AdminOnly
    @PostMapping("/refresh")
    public Status refresh() {
        return knowledgeBase.refresh();
    }
}
