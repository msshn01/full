# ŞehirAsistan (çalışma adı)

> Hackathon'26 — GDG on Campus EBYÜ · Tema: Akıllı şehir

**Her gün kullandığınız şehir uygulaması, deprem anında hayat kurtaran uygulamaya dönüşür.**

## Ekip

| İsim | Sorumluluk |
|---|---|
| Emircan | Günlük kısım + uygulama arayüzü |
| İzzet | İhbar + triyaj modeli |
| Musa | Acil durum / kriz modu |
| Temel | Web paneli + LLM asistan |

## Problem

_TODO: Erzincan'da vatandaşın günlük şehir bilgisine ve belediyeye ulaşması dağınık. Kriz anında (deprem) ise kimse yeni uygulama indirmez._

## Çözüm

_TODO: tek uygulama — günlük kısım, LLM şehir asistanı, ihbar (kendi triyaj modelimiz), kriz modu + belediye/AFAD paneli._

## Mimari

```
Flutter mobil (vatandaş) ─┐
                          ├──► Spring Boot API ──► Supabase PostgreSQL (+ pgvector)
Flutter web (panel) ──────┘        │
                                   ├──► Python triyaj servisi (FastAPI, kendi modelimiz)
                                   ├──► Gemini (asistan + yedek sınıflandırma, Spring AI)
                                   ├──► Open-Meteo, AFAD (dış veriler)
                                   └──► FCM (kriz modu push)
```

## Teknolojiler

- **Mobil + panel:** Flutter (Android + web)
- **Sunucu:** Spring Boot 4, Java 17, Spring AI
- **Veri:** Supabase PostgreSQL + pgvector, Supabase Storage
- **Yapay zekâ:** Google Gemini; Python (FastAPI, scikit-learn) triyaj modeli
- **Harita:** flutter_map + OpenStreetMap

## Kurulum

Gereksinimler: JDK 17+, Flutter 3.27+, Python 3.11+.

```powershell
# 1) Sunucu: server/.env.example dosyasını server/.env olarak kopyala ve doldur
cd server; .\mvnw spring-boot:run

# 2) Triyaj servisi
cd triage; python -m venv .venv; .venv\Scripts\activate; pip install -r requirements.txt; uvicorn app.main:app --port 8000

# 3) Mobil uygulama (Android emülatör)
cd app; flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080

# 4) Web paneli
cd app; flutter run -d chrome -t lib/main_panel.dart --dart-define=API_BASE_URL=http://localhost:8080 --dart-define=ADMIN_KEY=dev-admin-key
```

## Çalışma mantığı ve özgün yönler

_TODO_

## Kullanılan Kaynaklar (API'ler, kütüphaneler, yapay zekâ araçları)

> Hackathon kuralı: kullanılan tüm üçüncü taraf kaynaklar burada belirtilir.

- **Yapay zekâ araçları (geliştirme):** Claude (Anthropic) — planlama, proje iskeleti ve kod yardımı
- **Spring Initializr** — sunucu proje iskeleti
- **Google Gemini API** — LLM asistan, yedek sınıflandırma
- **Open-Meteo** — hava durumu / hava kalitesi
- **OpenStreetMap** — harita
- **Triyaj eğitim verisi** — sentetik; Gemini ve Claude ile üretildi. Üslup için Şikayetvar'daki herkese açık şikayetler incelendi, metinleri eğitimde kullanılmadı. Ayrıntı: `triage/data/README.md`
- **RAG dokümanları** (`server/src/main/resources/rag-docs/`): AFAD deprem bilinçlendirme rehberleri (afad.gov.tr), 112 Acil Çağrı Merkezi (112.gov.tr), AFAD deprem bilgileri (deprem.afad.gov.tr), Karayolları Genel Müdürlüğü kış uyarıları (kgm.gov.tr). Metinler bu kaynaklardan özetlenerek Claude yardımıyla yazıldı; her dosyanın başında kaynağı ve tarihi var.
- _TODO: AFAD/Kandilli, RSS kaynakları…_
