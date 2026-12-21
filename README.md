# Yeşil İz Ankara — Android uygulaması

Ankara için sürdürülebilirlik uygulaması (Flutter). Kullanıcı atığını doğru yere atar, çevre sorunlarını bildirir ve
bina/işletme/park gibi yerlerin sürdürülebilirliğini değerlendirir.

## Sürüm 0.2 – yenilikler
- **♻️ Geri dönüşüm noktaları katmanı:** Ankara merkezindeki geri dönüşüm kumbaraları, atık getirme merkezleri,
  depozito iade makineleri ve atık konteynerleri OpenStreetMap'ten indirilir ve telefonda saklanır (7 günde bir güncellenir).
- **"Nereye atarım?"**: Atık türünü seç (plastik, cam, kâğıt, metal, pil, elektronik, tekstil, atık yağ) → nasıl
  ayrıştırılacağı + sana en yakın uygun noktalar ve mesafeleri.
- **⚠️ Sorun bildir:** Taşmış/kırık kutu, yanlış atık, kirlilik… Kategori + fotoğraf + otomatik GPS. Haritada kırmızı
  işaret olarak görünür, "çözüldü" diye işaretlenebilir.
- **Haritaya uzun bas** → orayı bildir veya değerlendir (koordinat yazmaya gerek yok).
- Harita altında 3 büyük buton, katman açma/kapama, kayıt **silme**, istatistiklerde bildirim ve nokta sayısı.
- GitHub Actions: kod zip'ten çıkarıldı, `flutter analyze` adımı eklendi, her branch'te APK derlenir.

## Klasör yapısı
```
lib/
  main.dart          ana ekran, harita, kayıtlar, değerlendirme ekranları
  eco_screens.dart   "Nereye atarım?", "Sorun bildir", nokta detayı, bildirim kartı
  recycling.dart     geri dönüşüm noktaları + atık türleri + OpenStreetMap indirme
  reports.dart       sorun bildirimi modeli ve kaydı
  criteria.dart      değerlendirme soruları ve puan hesabı
  models.dart        değerlendirme nesnesi modeli
  storage.dart       değerlendirmelerin telefonda saklanması
  device.dart        GPS ve fotoğraf yardımcıları
scripts/patch_android.py   Android izinlerini (internet, konum, kamera) ekler
.github/workflows/build-apk.yml   GitHub'da otomatik APK derleme
```

## Geliştirme süreci (adım adım)

### A) Bilgisayarda Flutter kurmadan: sadece GitHub ile
1. Kodu değiştir (VS Code'da), `git add . && git commit -m "ne yaptım" && git push`.
2. GitHub'da deponun **Actions** sekmesine gir → en üstteki çalışma ~6–10 dk sürer.
3. Yeşil ✓ olunca çalışmaya tıkla → en altta **Artifacts → yesil-iz-ankara-apk** indir → içindeki `app-release.apk`'yı telefona at.
4. Kırmızı ✗ olursa: çalışmaya tıkla → kırmızı adımı aç. **"Kodu kontrol et"** adımında hangi dosyanın hangi satırında hata olduğu yazar.

### B) Bilgisayarda Flutter ile (daha hızlı deneme: telefonda anında görürsün)
Ubuntu:
```bash
sudo snap install flutter --classic      # Flutter SDK
flutter doctor                           # eksikleri listeler; Android Studio'yu kurup Android SDK'yı yükle
flutter doctor --android-licenses        # lisansları kabul et
```
Telefonda: Ayarlar → Telefon hakkında → "Yapım numarası"na 7 kez dokun → Geliştirici seçenekleri → **USB hata ayıklama** aç.
Telefonu USB ile bağla, proje klasöründe:
```bash
flutter create --platforms=android --org org.yesilizankara --project-name yesil_iz_ankara .   # ilk seferde
rm -f test/widget_test.dart                                                                    # ilk seferde
python3 scripts/patch_android.py                                                               # ilk seferde
flutter pub get
flutter run          # uygulama telefonda açılır; kodu kaydedip terminalde "r" → değişiklik anında görünür
flutter build apk --release   # paylaşılacak APK: build/app/outputs/flutter-apk/app-release.apk
```

### Ekip çalışması önerisi
- Herkes kendi özelliği için branch açsın: `git checkout -b qr-kumbara` → push → GitHub'da **Pull Request** aç.
- Actions her branch'te APK derler; PR'daki APK telefonda denenip onaylanınca `main`'e birleştirilir.

## Sonraki adımlar (yol haritası)
1. **Ortak veritabanı (Firebase):** Bildirim ve değerlendirmeler herkesin telefonunda görünsün. Şu an her şey telefonda yerel.
2. **QR'lı kumbara sayfası** (`mobile_scanner` paketi): Kumbaradaki QR okutulunca "ne atılır", "doldu/kırık" butonları.
3. **Kısa, gözlemlenebilir sorular:** Vatandaşın göremeyeceği sorular ("enerji tüketimi takip ediliyor mu?") yerine
   "pipet veriyor mu?", "çöpler ayrı toplanıyor mu?" gibi 3–5 hızlı evet/hayır sorusu.
4. **Puan / rozet:** Bildirim ve doğru atık için XP; konum kumbaraya 50 m'den yakınsa geçerli.
5. **Belediye görünümü:** En çok "doldu" bildirimi alan kumbaralar listesi.

## Gizlilik ve veri notları
- Konum yalnızca kullanıcı istediğinde (GPS düğmesi, bildirim ekranı, "Nereye atarım?") alınır; arka planda takip yok.
- Fotoğraflar ve kayıtlar uygulamanın kendi alanında, telefonda saklanır; hiçbir sunucuya gönderilmez.
- Geri dönüşüm noktaları © OpenStreetMap katkıcıları (ODbL) — gönüllü verisidir, eksik/yanlış olabilir.
- Puanlar vatandaş öz değerlendirmesidir; resmî sertifika değildir.
- Yayına çıkmadan önce KVKK aydınlatma metni, fotoğraf güvenliği (yüz/plaka bulanıklaştırma) ve moderasyon gerekir.

## Sürüm 0.5 – Topluluk (Firebase)
- Takma adla (anonim) giriş; e-posta/şifre yok.
- Herkesin görebildiği yerler ve yorumlar (Google Haritalar gibi): ortalama puan, kaç kişinin değerlendirdiği.
- Kafeler için 30 saniyelik **hızlı yeşil kontrol** (6 evet/hayır sorusu) + rozetler (☕ Kendi bardağın, 🚰 Su doldurma…).
- 🌟 **Yeşil Yıldız**: ortalama ≥ 90 ve en az 3 değerlendirme. 📜 **Sıfır Atık Belgeli**: yalnızca yönetici Firebase konsolundan
  `places/<id>` belgesine `certified: true` (boolean) ekleyerek verir.
- Uygunsuz yorum bildirme: 3 farklı kişi bildirince yorum gizlenir. Yönetici konsoldan silebilir.
- Sorun bildirimleri herkese görünür; yalnızca bildiren kişi "çözüldü" işaretleyebilir/silebilir.
- Fotoğraflar paylaşılmaz, telefonda kalır.
- Güvenlik kuralları: `firestore.rules` (Firebase konsolu → Firestore → Rules'a yapıştırılır).
- İnternet/Firebase yoksa uygulama yerel modda çalışmaya devam eder.
