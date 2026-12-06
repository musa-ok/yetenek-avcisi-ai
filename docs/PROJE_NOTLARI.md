# Scoutiq (Yetenek Avcısı) — Proje notları

Tek kaynak: yol haritası, mimari özet, birleşik OVR, backlog ve ölçekleme notları.

Detaylı stack listesi: kök `TECHNICAL_DOCS.md`. Kurulum: kök `README.md`.

---

## Backend mimarisi (özet)

```
backend/
  main.py              # Uvicorn girişi
  app_factory.py       # FastAPI + router kayıtları
  config.py            # ENVIRONMENT, AUTO_CREATE_TABLES
  deps.py              # auth / scout / admin
  database.py
  services/            # analiz, rating, keşfet, combined_rating, …
  routers/
    auth.py
    product_features.py  # keşfet, karşılaştırma, favoriler, bildirimler
    multivideo.py        # highlight / slot oturumları, yükleme, analiz
    account_admin.py     # scout onayı, admin, setup, KVKK
    api_routes.py        # profil, oyuncu listesi/detay, puanlama, video
```

`multivideo` router'ı `api_routes`'tan önce kaydedilir; `/players/multivideo/...`
yolları `/players/{player_id}` tarafından yakalanmasın diye (bkz. `app_factory.py`).

- **Geliştirme:** `ENVIRONMENT=development`, `AUTO_CREATE_TABLES=true` → tablolar otomatik.
- **Production:** `ENVIRONMENT=production` → yalnızca `alembic upgrade head`; `/setup/*` kapalı.
- Çalışan uygulama `app_factory` üzerinden; eski tek dosya monolith kaldırıldı.

---

## Tamamlanan analiz yol haritası

| # | Konu | Durum |
|---|------|--------|
| 1 | Slot bazlı finalize (`slot_v1`, rubrik + ağırlıklı OVR) | ✅ |
| 2 | Yüklemede sıkı doğrulama | ✅ |
| 3 | Koşu: OpenCV + sanal kapı + yükleme kalite kontrolü | ✅ |
| 4 | Rubrik kütüphanesi (`slot_rubrics.py`) | ✅ |
| 5 | Şeffaflık (`slot_breakdown` UI) | ✅ |
| 6 | Scout + AI birleşik OVR | ✅ `combined_rating.py` |
| — | Forvet dripling tek video; çift video yalnızca **Hız** | ✅ |

### Highlight v1 geçişi (2026)

- **Yeni yükleme:** Tek maç özeti videosu (3–4 dk) + AI mevki önerisi (`analysis_type: highlight_v1`).
- **Eski oturumlar:** `slot_v1` kayıtları salt okunur arşiv; liste/detay/karşılaştırma çalışır, yeni slot/koşu yüklemesi kapalı (410).
- **API:** `create-highlight`, `upload-highlight`, `finalize-highlight`, `confirm-position`.
- **Migration:** `backend/migrations/add_highlight_columns.sql`.

### Veri kaynakları

| Kaynak | Nerede | Alanlar |
|--------|--------|---------|
| AI | `players_multivideo.overall_rating`, `skill_scores` | OVR, PAC…PHY, `slot_breakdown` |
| Scout | community rating | PAC…PHY, `rating_count` |
| Koşu | `kosu_videos_by_slot` | `timing_sec`, `timing_source` |

---

## 6. adım — Birleşik OVR (uygulandı)

**Sorun:** AI OVR ile scout topluluk puanı ayrı gösteriliyordu.

**Çözüm:** `backend/services/combined_rating.py`

| Scout sayısı | Ağırlık |
|--------------|---------|
| 0 | %100 AI |
| 1–2 | %70 AI + %30 topluluk |
| ≥3 | %45 AI + %55 topluluk |

**API alanları:** `overall_rating` (görünür/birleşik), `ai_ovr`, `community_ovr`, `combined_ovr`, `combined_rating`, `community_rating`.

**Keşfet:** Liste `overall_rating` ile sıralanır (birleşik); `min_ovr` / `max_ovr` filtreleri birleşik skora göre sonradan uygulanır.

**Flutter:** `CombinedOvrStrip` — oyuncu detayda AI · Topluluk · Birleşik.

DB’deki `overall_rating` yalnızca AI kalır; birleşik skor yanıtta hesaplanır.

---

## Production / DevOps (5–6–7 uygulandı)

| Alan | Durum |
|------|--------|
| Refresh token + revoke (DB) | ✅ `/auth/refresh`, `/auth/logout` |
| Env validation (prod/staging) | ✅ `config.validate_settings()` |
| `/setup/*` prod kapalı | ✅ |
| Upload rate limit | ✅ `UploadRateLimitMiddleware` |
| KVKK silme + export | ✅ `DELETE/GET /users/me` |
| Scout belge magic-byte | ✅ `file_validation.py` |
| CI (pytest + flutter test) | ✅ `.github/workflows/ci.yml` |
| Docker Compose | ✅ `docker-compose.yml` |
| Sunum verisi (hesaplar, örnek oyuncular) | ✅ `demo_seed.py` — bkz. SUNUM.md |
| Sentry (opsiyonel) | ✅ `SENTRY_DSN` |
| API v1 prefix | ✅ `/api/v1/...` + kök uyumlu |
| FIFA watermark + deep link | ✅ paylaşım + `yetenekavcisi://` |
| Scout referral | ✅ `/auth/me/referral` |
| Story 9:16 export | ✅ paylaşım seçeneği |
| Crashlytics | ✅ Firebase (yapılandırma varsa) |

**Prod env örneği:** `ENVIRONMENT=production`, `SECRET_KEY=...`, `DATABASE_URL=postgresql://...`, `GEMINI_API_KEY=...`

---

## Sonraki işler (backlog)

### Koşu — Faz 2

- [ ] Koşu çekim ekranı: kadraj overlay, geri sayım
- [ ] MediaPipe Pose ile çizgi geçişi
- [ ] Gemini + CV hibrit koni/çizgi
- [ ] `flat_timing_sec` tam API + liste UI
- [ ] İsteğe bağlı scout onaylı manuel süre düzeltme

### Analiz — Faz 3

- [ ] Rubrik v2 + mevki genişletme
- [ ] Çapraz doğrulama (yüksek OVR)
- [ ] Yaş/cinsiyet norm tablosu
- [ ] Eski kayıtlar için toplu re-finalize

### Altyapı

- [ ] `analyze_multiple_videos` legacy temizliği
- [ ] `google-generativeai` (desteği bitti) → `google-genai` geçişi (`vision.py`)
- [ ] `flutter analyze` uyarılarını sıfırla, CI'da `--no-fatal-warnings` bayrağını kaldır
- [ ] Celery/RQ kuyruk (aşağıda)

### Ürün / UX

- [x] Kartlarda “AI tahmini” kısa uyarı (`CombinedOvrStrip`)
- [x] Keşfet: min birleşik OVR, min scout sayısı filtresi
- [x] Düşük güvenli (< %60) AI mevki önerisinde kullanıcı onayı (`PlayerStatsScreen`)

### Öncelik önerisi

1. Koşu kamera overlay  
2. MediaPipe / hibrit CV  
3. Rubrik v2 + re-finalize  

---

## Analiz kuyruğu — ölçeklenince

**Şu an (MVP):** `BackgroundTasks` → `run_multivideo_finalize` (`analysis_worker.py`); Flutter `analysis-status` poll.

**Ne zaman yükselt:** çok eşzamanlı analiz, restart’ta kayıp iş, çoklu API instance, Gemini timeout.

**Hedef:**

```
API → Redis job → 202
Worker → run_multivideo_finalize → analysis_status
```

**Dokunulacaklar:** `api_routes.py` finalize, `analysis_worker.py`, `multi_upload_service.dart` poll, env `REDIS_URL`.

---

## Arayüz ve sağlamlaştırma (Kasım 2026)

**Tasarım dili** — tek kaynak `lib/core/theme/scoutiq_theme.dart`
(`ScoutiqColors`, `ScoutiqText`, `ScoutiqGradients`, tüm Material bileşen temaları).
Ortak bileşenler `lib/widgets/design/scoutiq_ui.dart`: `ScoutiqCard`,
`ScoutiqPrimaryButton`, `OvrBadge`, `OvrDial`, `StatRadar`, `ScoutiqStatCell`,
`ScoutiqBottomNav`, `ScoutiqEmptyState`. Eski `AppColors` / `k*` sabitleri aynı
palete bağlıdır; yeni kodda doğrudan `ScoutiqColors` kullanın.

**`main.dart`** yalnızca açılış ve yönlendirmeyi tutar; ekranlar `part` dosyalarında:
`app/l10n.dart`, `screens/auth|home|explore|profile|player/…`. Aynı kütüphane
oldukları için importlar `main.dart`'ta kalır.

**Takılan analizler** — `services/analysis_state.py`: `pending` / `processing`
durumunda 20 dk'dan (`ANALYSIS_STALE_MINUTES`) uzun kalan kayıt, durum sorgusunda
veya yeniden finalize'da `failed` + yeniden denenebilir yapılır. Redis kuyruğuna
geçene kadar süreç yeniden başlatmalarına karşı emniyet.

**Diğer** — highlight yüklemede 200 MB sınırı (`read_video_upload`), Gemini dosya
beklemesinde zaman aşımı (`GEMINI_FILE_TIMEOUT_SEC`, varsayılan 300 sn), istisna
metni yerine kullanıcıya genel hata mesajı, CORS'ta joker kökenle kimlik bilgisi kapalı.

**Migration** — highlight kolonları artık Alembic'te: `b9c5d3e2f006`
(kolonlar elle eklendiyse atlar). `backend/migrations/*.sql` yalnızca arşiv.

**İkon** — `python3 scripts/render_app_icon.py` → `dart run flutter_launcher_icons`.

## Geliştirme komutları

```bash
cd backend && pip install -r requirements.txt
DATABASE_URL=sqlite:///./scout_app.db ENVIRONMENT=development AUTO_CREATE_TABLES=true \
  uvicorn main:app --host 0.0.0.0 --port 8000 --reload

cd yetenek_avcisi && flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

Backend Python 3.10+ ister. Testler (geçici SQLite, dış servis çağrısı yok):

```bash
cd backend && pytest ../tests -q
cd yetenek_avcisi && flutter test
```

Eski analizler için oyuncuda **yeniden finalize** gerekir (`slot_v1`, OpenCV timing).

---

## 📌 Bekleyen Notlar & Rapor Uyum Maddeleri

### 1. İsimlendirme & Proje Raporu Uyumu
- **Durum:** Proje teslim raporunda projenin adı **"Yetenek Avcısı"** olarak belirtildi, ancak mobil uygulamada **"Scoutiq"** markalaması kullanılıyor.
- **Not:** Hocaya sunum ve raporda *"Yetenek Avcısı (Scoutiq platformu)"* olarak açıklanacak / arayüzde gerekirse Yetenek Avcısı ibaresi vurgulanacak.

### 2. "Profili Tamamla" Kartı & Doluluk Göstergesi (UI/UX)
- **Özellik:** Oyuncu/kullanıcı ana ekranında veya profil sayfasında profil doluluk yüzdesi göstergesi (örn: **"%70 Dolu"** progress bar / dairesel yüzde).
- **İçerik / Motivasyon Metni:** 
  > *"Scoutlar ve gözlemciler tarafından daha kolay keşfedilmek ve sana rahatça ulaşabilmeleri için profilini tamamla!"*
- **Aksiyon:** Kullanıcıyı eksik bilgileri (mevki, boy/kilo, ayak, iletişim bilgisi, video vb.) doldurmaya yönlendiren hızlı "Profili Tamamla" butonu.

---

*Son güncelleme: 6. adım birleşik OVR + dokümantasyon birleştirme.*
