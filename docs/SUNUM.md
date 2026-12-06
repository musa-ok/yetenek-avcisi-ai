# Sunum rehberi

Örnek veri `backend/demo_seed.py` ile kurulur: 16 analiz edilmiş futbolcu (U15–U21, 8 şehir),
3 scout, bir scout başvurusu ve bir admin; profil görüntülenmeleri, iletişim istekleri,
kayıtlı aramalar, favori listeleri, scout notları/puanları ve bildirimler hazır gelir.
Bütün adresler `example.com` (kimseye e-posta gitmez), telefonlar `+90 500 000 ….` (sahte).

## Hesaplar

Şifre hepsinde aynı: yerelde ve Mac demo'da **`sunum2026`**, canlıda `DEMO_SEED_PASSWORD` ne verildiyse.

| Hesap | E-posta | Ne gösterir |
|---|---|---|
| Futbolcu, 16 yaş | `arda@example.com` | %85 profil kartı, 3 analiz (71→76→79), öne çıkan anlar, 3 scout baktı, bekleyen iletişim isteği (**veli onayı** ister) |
| Futbolcu, 19 yaş | `emre@example.com` | %100 profil ("Profili tam"), sıralamada 1., bekleyen iletişim isteği (veli onayı yok) |
| Yeni futbolcu | `yeni@example.com` | %0 profil, analiz yok: "Video yükle" ve profil tamamlama önerileri |
| Scout | `scout@example.com` | Keşfet, sıralama, 2 kayıtlı arama, 2 favori listesi, notlar, 3 giden istek |
| Scout başvurusu | `bekleyen@example.com` | "Scout Onay Bekliyor" ekranı |
| Admin | `admin@example.com` | Bekleyen başvuru (örnek belge) → onayla / reddet |

## Nerede açılır

1. **Mac demo (internetsiz):** Masaüstündeki `Yetenek Avcısı Demo (Mac).zip` → aç → giriş ekranında
   "Oyuncu olarak / Scout olarak". Sunucuya hiç bağlanmaz; video yükleme ve analiz kapalıdır.
2. **Telefon (TestFlight) + canlı sunucu:** Render → Environment → `DEMO_SEED_PASSWORD=<şifre>` ekle,
   backend'i yeniden deploy et. Açılışta demo verisi bir kez kurulur (zaten varsa dokunmaz).
   Ücretsiz Render uyuyor: sunumdan 1–2 dakika önce uygulamayı bir kez aç.
3. **Yerel:** `cd backend && DATABASE_URL=sqlite:///./sunum.db uvicorn main:app --port 8000`
   (açılışta veri kurulur), uygulamayı `--dart-define=API_BASE_URL=http://127.0.0.1:8000` ile çalıştır.

## Önerilen akış (~10 dk)

1. **Futbolcu (Arda):** ana sayfada profil yüzdesi ve "Sıradaki: Profil fotoğrafı" önerisi →
   istatistikler ve gelişim (71→76→79) → profil görüntülenme grafiği → analiz detayında
   öne çıkan anlar (dokununca video o saniyeden başlar) → bildirimler.
2. **Scout (Selim):** Keşfet'te İzmir + Forvet filtresi → Sıralama (U17) → Kayıtlı aramalar →
   Emre'nin detayı: AI / Scout / Birleşik puan, telefon açık (istek onaylı) → WhatsApp.
   Arda'nın detayında telefon gizli → **İletişim iste**.
3. **Arda'ya dön:** gelen isteği veli onayıyla kabul et → Scout'ta Arda'nın telefonu açılır.
4. **Admin:** Hakan Er'in başvurusu → Belgeyi gör → Onayla. `bekleyen@example.com` artık scout.
5. **Yeni hesap (Kaan):** %0 profil → Video yükle. Canlı analiz yalnızca Render'daki
   `GEMINI_API_KEY` geçerliyse çalışır; sunumdan önce bir kez dene.

## Bakım

- Tarihleri bugüne çekip baştan kurmak: `cd backend && python demo_seed.py --reset`
  (canlıda Render Shell'de, `DEMO_SEED_PASSWORD` tanımlıyken).
- Sunumdan sonra canlıdan silmek: `cd backend && python demo_seed.py --delete`, ardından
  Render'dan `DEMO_SEED_PASSWORD`'ü kaldır. Repo herkese açık; canlıda varsayılan şifre kullanılmaz.
- Mac demo verisini yenilemek: `python scripts/build_demo_data.py`, sonra
  `flutter build macos --release --dart-define=DEMO_MODE=true --dart-define=API_BASE_URL=https://demo.invalid`.
