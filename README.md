# Bütçe Cüzdan

Aylık gelirden kategori oranlarıyla bütçe oluşturan, cüzdan ve harcama takibi yapan, Wear OS/watchOS senkronizasyon arayüzü içeren Flutter uygulaması.

## Özellikler

- İki aşamalı bütçe dağıtımı: gelir × kategori oranı
- Kategori adı, oranı ve tutarını düzenleme
- Cüzdan/harcama sekmesi
- Saat özeti, hızlı harcama ve son işlemleri geri alma
- Cihazda kalıcı veri saklama

## Kurulum

Flutter SDK kurulu bir ortamda:

```bash
flutter pub get
flutter run
flutter test
```

## Platform notları

- Ana mobil uygulama: Android/iOS
- Wear OS ve watchOS hedefleri eklenebilir; mevcut `WatchSyncService` MethodChannel üzerinden saatle veri alışverişi için hazırdır.
