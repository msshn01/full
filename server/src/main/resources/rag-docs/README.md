# RAG dokümanları

Asistanın bilgi tabanı. Örnek: AFAD deprem rehberleri, belediye hizmetleri, ihbar birimleri, acil numaralar.
Her dokümanın kaynağı README'deki "Kullanılan Kaynaklar" bölümüne eklenir. Sahibi: Temel.

## Biçim
Her dosya Markdown'dır ve başında front-matter vardır:

```
---
title: Doküman başlığı
source: Bilginin alındığı kurum / kaynak
url: https://...        (yoksa boş)
updated: 2026-12-14     (bilginin tarihi; cevapta kaynak tarihi olarak gösterilir)
---
```

Metin `## ` başlıklarından parçalara bölünür; her bölüm tek başına anlaşılır olmalı.

## Nasıl çalışır
- Açılışta tüm dosyalar okunur, bellek içi anahtar kelime dizini kurulur (veritabanı ve embedding gerekmez).
- `AI_EMBEDDING=google-genai` ve `AI_VECTORSTORE=pgvector` açıksa parçalar arka planda pgvector'e yüklenir. Her dokümanın SHA-256 özeti tutulur; sadece değişen dokümanlar yeniden yüklenir, silinenler depodan kalkar.
- Anlam araması hata verirse veya sonuç bulamazsa anahtar kelime aramasına düşülür.
- Yeni doküman ekleyince: sunucuyu yeniden başlat veya panelden `POST /api/assistant/knowledge/refresh`.
- Canlı veri (ihbar, duyuru, kesinti, hava) buraya konmaz; asistan onları araçlarla alır.
