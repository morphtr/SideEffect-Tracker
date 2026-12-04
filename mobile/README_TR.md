# SideEffect Tracker — Mobil Uygulama (Student 3, Hafta 1–3)

Bu klasör, haftalık plandaki **Student 3 (Mobile app developer and tester)** görevlerinin 1., 2. ve 3. haftasını kapsıyor.

| Hafta | Görev (plandan) | Bu pakette | Toplantıda göstereceğin |
|---|---|---|---|
| 1 (9–15 Kas) | Flutter + Android emülatör kur, resmi "first app" codelab'ı bitir | `week1_codelab_namer_app/` | Emülatörde çalışan demo uygulama |
| 2 (16–22 Kas) | 3 ekranın eskizi; ilaç listesi ekranı (ekle/sil, backend yok) | `docs/screen_sketches.png`, `lib/screens/medicine_list_screen.dart` | Eskizler + çalışan ilaç listesi |
| 3 (23–29 Kas) | Günlük ekranı: not yaz, tarihle kaydet, eski notları listele (telefonda) | `lib/screens/diary_screen.dart` | Çalışan günlük ekranı |

---

## Hafta 1 — Kurulum

1. **Flutter SDK** kur: https://docs.flutter.dev/get-started/install (işletim sistemini seç → "Android" hedefi).
2. **Android Studio** kur → *More Actions → SDK Manager*'dan Android SDK, *Command-line Tools* ve *Build-Tools*'u işaretle.
3. **Emülatör**: Android Studio → *Device Manager → Create Device* → ör. Pixel 7, API 34 → başlat.
4. Terminalde kontrol et:
   ```
   flutter doctor
   flutter doctor --android-licenses   # hepsine "y"
   ```
   Android satırlarında ✓ görmen yeterli.
5. **Codelab**: https://codelabs.developers.google.com/codelabs/flutter-codelab-first
   ("Your first Flutter app" — rastgele kelime çifti üreten *namer_app*). Sonuna kadar bitir, emülatörde çalıştır.
   → **Toplantıda:** codelab uygulamasını emülatörde çalıştırıp göster.

> Codelab'ı kendin yapman önemli: hafta 9'da bireysel savunmada kodunu canlı açıklaman ve değiştirmen istenecek.

---

## Hafta 2–3 — Bu projeyi çalıştırma

`android/` ve `web/` klasörleri hazır, `flutter create` çalıştırmaya gerek yok.

```bash
# 1) Bu klasöre gir
cd mobile

# 2) Paketleri indir
flutter pub get

# 3) Emülatör açıkken çalıştır
flutter run

# 4) Kontroller (ikisi de temiz: "No issues found!", "All tests passed!")
flutter analyze
flutter test
```

Flutter 3.50.1 (Dart 3.14) ile Android 16 (API 36) emülatörde test edildi.
Proje yolunda Türkçe karakter (ç, ş, ğ, ü...) ya da boşluk olmasın (örn. `C:\src\...`), yoksa Android derlemesi hata verebilir.

GitHub: Student 1'in açtığı grup reposunda bu klasörü `mobile/` adıyla koy. Her hafta ayrı commit at (ör. `Week 2: medicine list screen`, `Week 3: diary screen`) — danışman ilerlemeyi git geçmişinden görebilir.

---

## Dosya yapısı

```
lib/
  main.dart                     Uygulama başlangıcı, tema
  screens/
    home_shell.dart             Alt menü (Medicines / Diary / Report)
    medicine_list_screen.dart   HAFTA 2: ilaç ekle / sil
    diary_screen.dart           HAFTA 3: not yaz, tarih seç, kaydet, listele
    report_screen.dart          Yer tutucu (Hafta 4'te yapılacak)
  models/
    medicine.dart               İlaç: id, ad, doz, eklenme tarihi
    diary_entry.dart            Not: id, metin, gün, yazılma zamanı
  services/
    local_storage.dart          Telefona kaydetme (shared_preferences + JSON)
  utils/
    date_format.dart            Tarih biçimlendirme ("Today", "Fri, 4 Dec 2026")
test/widget_test.dart           3 otomatik test (ilaç ekle/sil, tekrar engeli, not kaydet)
docs/screen_sketches.png        3 ekranın eskizi (Hafta 2 teslimi)
```

---

## Özellikler

**İlaç listesi (Hafta 2)**
- "Add medicine" butonu → ilaç adı (zorunlu) + doz (opsiyonel)
- Aynı ilaç iki kez eklenemez (büyük/küçük harf fark etmez)
- Sola kaydırarak veya çöp kutusu ikonuyla silme, **UNDO** ile geri alma
- Liste alfabetik; uygulama kapanıp açılınca kaybolmaz

**Günlük (Hafta 3)**
- Serbest metin not ("I feel dizzy and my stomach hurts")
- Tarih seçici: bugün ya da geçmiş bir gün (gelecek tarih seçilemez)
- Metin boşken "Save" pasif
- Eski notlar: en yeni gün en üstte; her notta gün + yazılma saati
- Kaydırarak silme + UNDO

---

## Toplantıda "bir kararını açıkla" için hazır cevaplar

- **Neden shared_preferences, neden SQLite değil?** Veri küçük ve geçici; Hafta 5'ten itibaren gerçek veri backend'den gelecek. Tüm kayıt kodu tek sınıfta (`LocalStorage`), sonra kolayca değiştirilebilir — ekranlar etkilenmez.
- **Neden `date` ve `createdAt` ayrı?** Kullanıcı dünkü belirtisini bugün yazabilir. Rapor için önemli olan belirtinin *hangi gün* olduğu (`date`); `createdAt` sadece sıralama ve kayıt için.
- **Neden IndexedStack?** Sekme değiştirince ekranlar yeniden oluşmaz; yarım yazılmış not kaybolmaz.
- **Neden tekrar eden ilaç engelleniyor?** Hafta 5'te her ilaç backend'e gönderilecek; aynı ilaç iki kez olursa raporda çift sonuç çıkar.
- **Neden metin `text` olarak saklanıyor?** Hafta 6'da bu metin olduğu gibi backend'e (Student 2'nin `extract_symptoms` fonksiyonuna) gidecek.

---

## Sıradaki (Hafta 4, 30 Kas – 6 Ara)

Rapor ekranı dummy veriyle + uyarı kuralları tablosu (yaygın / nadir yan etki; doktora gitmeyi gerektiren kırmızı bayrak belirtiler: göğüs ağrısı, nefes darlığı, ciddi alerjik reaksiyon). Eskizdeki 3. ekran bunun taslağı.
