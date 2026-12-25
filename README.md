# Yeşil İz Ankara

Ankara için geri dönüşüm ve sürdürülebilirlik uygulaması (Flutter, Android).

- Haritada geri dönüşüm kumbaraları, atık getirme merkezleri ve depozito iade makineleri
- "Nereye atarım?": atık türüne göre en yakın uygun nokta
- Sorun bildirme (taşmış/kırık kutu, yanlış atık, kirlilik)
- Bina, işletme, park vb. yerleri sürdürülebilirlik açısından değerlendirme
- Kafeler için 6 soruluk hızlı kontrol, kullanıcı yorumları ve rozetler
- QR: kumbara ve kafe QR kodları, kutu durumu bildirme, yeşil puan

## Klasörler

```
lib/
  main.dart             ana ekran, harita, kayıtlar, profil
  criteria.dart         değerlendirme soruları ve puanlama
  models.dart           veri modeli
  storage.dart          yerel kayıt
  recycling.dart        geri dönüşüm noktaları
  reports.dart          sorun bildirimleri
  eco_screens.dart      nereye atarım, sorun bildir
  location_picker.dart  haritadan konum seçme
  community.dart        firebase (giriş, yorumlar, bildirimler)
  place_screen.dart     yer sayfası, hızlı kontrol
  qr.dart               qr içeriği, okuyucu, etiket
  bin_screen.dart       qr ile açılan kutu sayfası, qr etiketleri listesi
  device.dart           gps, fotoğraf
assets/recycling_points.json   uygulamaya gömülü noktalar
scripts/fetch_points.py        noktaları OSM'den günceller
scripts/patch_android.py       android izinleri ve paket adı
firestore.rules                firestore güvenlik kuralları
```

## Derleme

APK her push'ta GitHub Actions ile derleniyor. Actions sekmesinden son çalışmaya girip Artifacts altından `yesil-iz-ankara-apk` indirilebilir.

Yerelde:

```bash
flutter create --platforms=android --org org.yesilizankara --project-name yesil_iz_ankara .
rm -f test/widget_test.dart
python3 scripts/patch_android.py
flutter pub get
flutter run                  # telefon usb ile bağlıyken
flutter build apk --release
```

Testler: `flutter test`

Noktaları güncellemek için: `python3 scripts/fetch_points.py`

## Firebase

Proje Firebase Authentication (anonim giriş) ve Cloud Firestore kullanıyor. Kurallar `firestore.rules` dosyasında, konsoldaki Rules sekmesine yapıştırılıyor.

Koleksiyonlar: `places`, `places/{id}/reviews`, `reports`, `flags`, `users`, `bins`, `binReports`, `greenActions`

Bir yere "Sıfır Atık Belgeli" rozeti vermek için konsoldan o `places` belgesine `certified: true` eklenir.

## QR

- Kutu: `yesiliz://kutu/<id>?ad=...&tur=cam` (tur: cam, ambalaj, kagit, pil, tekstil, yag, karma)
- Mekan: `yesiliz://mekan/<id>?ad=...`
- Uygulamada sağ üstteki QR butonuyla ya da telefonun kamerasıyla okutulabilir.
- Kayıtlı olmayan bir kutu/mekan QR'ı okutulursa, okutan kişinin konumuyla kaydedilebilir.
- "Atık bıraktım" için kutuya 50 m, "kendi bardağım" ve "yerinde" değerlendirme için mekâna 100 m yakın olmak gerekiyor. Her kutu/mekan için günde bir kez puan.
- Profil → QR etiketleri: kayıtlı kutu ve mekânların QR'ları, demo kutu ekleme.

## Notlar

- Konum sadece kullanıcı istediğinde alınıyor.
- Fotoğraflar telefonda kalıyor, paylaşılmıyor.
- Puanlar kullanıcı değerlendirmesi, resmî sertifika değil.
- Harita ve nokta verisi: © OpenStreetMap katkıcıları (ODbL)

## Yapılacaklar

- [x] QR'lı kumbara ve kafe sayfası
- [ ] Fotoğraf paylaşımı (Firebase Storage)
- [ ] Belediye kumbara verisinin eklenmesi
- [ ] Deneyap Kart ile doluluk sensörü
