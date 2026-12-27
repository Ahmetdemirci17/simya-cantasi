<div align="center">

# Simya Çantası — Kara İmbik (v3.0)

**Karanlık gotik 2D sanat dili, canlı parçacık efektli Flame savaş arenası ve sıra bağımlı simya tepkimeleriyle geliştirilmiş taktik mobil roguelike oyunu.**

[![Flutter](https://img.shields.io/badge/Flutter-3.50+-02569B?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev/)
[![Flame](https://img.shields.io/badge/Flame-1.38.2-E05A2B?style=flat-square)](https://flame-engine.org/)
[![Release](https://img.shields.io/badge/Android_APK-v3.0.0-7D2D16?style=flat-square)](#-android-apk-indir-v300)
[![Tests](https://img.shields.io/badge/Tests-45%2F45_Passing-22C55E?style=flat-square)](#-geliştirme-ve-derleme)

[Android APK](#-android-apk-indir-v300) · [Ekran Görüntüleri](#-ekran-görüntüleri) · [Sınıflar & Tepkimeler](#-sınıflar-ve-simya-tepkimeleri) · [Mimari](#-proje-mimarisi) · [Derleme](#-geliştirme-ve-derleme)

</div>

![Simya Çantası — Kara İmbik](assets/images/menu_cover.png)

---

## Android APK İndir (v3.0.0)

Android telefonunuzda doğrudan kurup oynamak için hazır derlenmiş **v3.0.0** Release APK dosyasını indirebilirsiniz:

- **[`simya-cantasi-v3.0.0.apk` — Doğrudan İndir (55.3 MB)](https://github.com/Ahmetdemirci17/simya-cantasi/raw/main/releases/simya-cantasi-v3.0.0.apk)**
- **[v3.0.0 Sürüm Notları (GitHub Releases)](https://github.com/Ahmetdemirci17/simya-cantasi/releases/tag/v3.0.0)**

> **Kurulum:** APK dosyasını telefonunuza indirin, açın ve gerekirse *"Bilinmeyen kaynaklardan uygulama yüklemeye izin ver"* seçeneğini onaylayın. Paket kimliği: `com.simyacantasi.game` (dikey ekran kilitli).

---

## Ekran Görüntüleri

<div align="center">

| Ana Menü (3 Sınıf & 4 Zorluk) | Dallanan Harita (`DAG`) | Canlı Savaş (`Flame`) | Kara Simya Kitabı (`14 Tepkime`) |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/menu.png" alt="Simya Çantası Ana Menü" width="210" /> | <img src="docs/screenshots/dag-map.png" alt="Simya Çantası Dallanan Harita" width="210" /> | <img src="docs/gameplay.png" alt="Simya Çantası Canlı Savaş Ekranı" width="210" /> | <img src="docs/screenshots/grimoire.png" alt="Kara Simya Kitabı" width="210" /> |

</div>

---

## Öne Çıkan Özellikler

- **Çoklu Düşman Sürüleri (`1v1`, `2v1`, `3v1`):** Arenada düşmana veya kartına dokunarak hedef değiştirebilir; **Zincir Yıldırım** (`Su → Elektrik`) ve **Alan (AoE)** tepkimeleriyle sürüleri tek hamlede kırabilirsiniz.
- **5 Satırlı Dallanan Harita (`DAG`):** *Sürü Çatışması*, *Elit Muhafız*, *Karanlık Sunak*, *Fener Kampı* (`+%40 Can` / `+1 Şarj` / *Ücretsiz Damıtma*) ve *Simya Sandığı* arasında kendi rotanızı çizersiniz.
- **Mağaza Kilidi (`🔒`) & Nadir Alan Şişeleri:** Fener Tüccarı'nda beğendiğiniz şişeleri kilitleyip **Reroll** atarken koruyabilirsiniz; 3 nadir hibrid Alan (AoE) şişesi (*Napalm Fıçısı*, *Veba Bombası*, *Fırtına Hücresi*) oyunun temposunu değiştirir.
- **Sonsuz Mahzen (`Bölüm IV+`) & Günlük İniş:** Bölüm 3 sonrası her katmanda ölçeklenen sonsuz mahzen (`+%28 Can`, `+%18 Hasar`, `+%25 Altın`) ve tarihe bağlı günlük mutasyonlu seferler (*İnce Cam*, *Fırtına Gecesi*, *Cömert Fener*, *Lanetli Bereket*).
- **Otomatik Kayıt & 8 Başarım:** Her adım JSON olarak kaydedilir (`▶ SEFERİNE DEVAM ET`). *İlk Kıvılcım, Usta Kimyager, Büyük Sentez, Kırık Cam Koleksiyoncusu, Sürü Avcısı, Ölümden Dönüş, Tutulma Fatihi, Sonsuzluğa İniş* başarımları Kara Simya Kitabı'nda takip edilir.
- **Özgün 2D Sanat, Müzik & Haptics:** 37 adet 4 kareli animasyonlu sprite sheet (`1024×256`), 15 sentezlenmiş ses efekti, 12 saniyelik kesintisiz karanlık zindan ambiyans müziği (`bgm_dungeon.wav`) ve bağımsız Efekt / Müzik / Titreşim kontrolleri.

---

## Sınıflar ve Simya Tepkimeleri

### 3 Oynanabilir Simyacı Sınıfı

| Sınıf | Rol | Pasif / Aktif Özellik |
| :--- | :--- | :--- |
| **Veba Simyacısı** | Dengeli Usta | *Klasik İmbik:* 6 temel elementle başlar, İmbik Basıncı `+%10`, ilk tur 2 ücretsiz Karıştır |
| **Fırtına Saatçisi** | Yüksek Gerilim | *Tesla Dinamosu:* Elektro-Şok & Süperiletken `+%25` hasar, `+10` Basınç ve `+10g` başlangıç altını |
| **Kan Cerrahı** | Yasak Damıtma | *Kan Damıtma (Aktif):* `-6 Can →` en az şarjlı şişeye `+1 Şarj` & hedefe `+2 Lanet` (`+8 Maks. Can`) |

### 10 Pozitif Sıralı Kombo

| Sıra / Tetikleyici | Tepkime Adı | Etki |
| :--- | :--- | :--- |
| `Islak (Su) → Elektrik` | **Elektro-Şok** | `+15` Bonus Hasar + Şok (`-%30` saldırı & kalkan engeli), Zincir Yıldırım |
| `Islak (Su) → Buz` | **Katı Donma** | Düşman DONAR (normal tur iptal / Boss `-%50` hasar) + `+8` Kalkan |
| `Donuk / Donmuş → Ateş` | **Termal Kırılma** | `+16` Zırh Delici Hasar + düşman kalkanının `%50`'si kırılır |
| `Yağlı (Zift) → Ateş` | **Cehennem Patlaması** | `+16` Bonus Hasar + `+6` Yanık (Alan hasarı) |
| `Zehirli (≥3) → Ateş` | **Gaz Patlaması** | Mevcut Zehir `×2.5` anlık patlama hasarı + `3` Yanık (AoE) |
| `Yağlı (Zift) → Zehir` | **Yapışkan Asit** | Düşman kalkanını tamamen eritir + Zehir `+%60` (`min +4`) |
| `Islak (Su) → Zehir` | **Zehirli Bataklık** | Veba bulaştırır ve alan zehri uygular |
| `Kalkanlı / Donuk → Elektrik` | **Süperiletken Ark** | Zırhı aşan yüksek elektrik boşalması |
| `Lanetli + Tepkime` | **Yasak Rezonans** | Lanet yüklerini ekstra patlama hasarına dönüştürür |
| `Yanık → Elektrik` | **Plazma Kıvılcımı** | Bonus hasar ve **`+1` Ekstra Hak** |

### 4 Negatif Karşı-Tepkime (Anti-Sinerji)

| Sıra | Karşı-Tepkime | Sonuç |
| :--- | :--- | :--- |
| `Yanık → Su` | **Sönme** | Alev etkisini söndürür |
| `Yağ → Su` | **Yıkanma** | Yağlı katmanı temizler |
| `Yağ → Elektrik` | **Yalıtım** | Elektrik hasarını düşürür |
| `Buz → Zehir` | **Donuk Damar** | Zehir etkisini zayıflatır |

### 4 Zorluk Seviyesi

| Seviye | İsim | Açıklama |
| :---: | :--- | :--- |
| **I** | Çırak | *İlk Damıtma* — Daha affedici düşmanlar ve öğrenmeye odaklı başlangıç |
| **II** | Simyacı | *Standart İniş* — `70 Can · 3 Hak · 45g · Reroll 10g` dengeli zaaf & kombo |
| **III** | Yasak Üstat | *Kül Mührü* — Daha sert sürüler ve yüksek taktik gereksinimi |
| **IV** | Karanlık Tutulma | *İki Fazlı Kıyamet* — En zorlu boss ve lanetli karo mücadelesi |

---

## Proje Mimarisi

```text
simya-cantasi/
├── assets/
│   ├── images/                     # 37 animasyonlu 4-kare sprite sheet, arka plan ve kapak sanatı
│   └── audio/                      # 15 WAV ses efekti ve karanlık zindan ambiyans müziği
├── docs/
│   ├── gameplay.png                # Fırtına Saatçisi canlı savaş ekranı
│   └── screenshots/                # Ana menü, dallanan harita ve Kara Simya Kitabı görüntüleri
├── releases/                       # Hazır Android APK sürümleri (v1.0.0 – v3.0.0)
├── tools/
│   ├── generate_dark_art.py        # Karanlık gotik 2D sprite ve sahne üretim scripti
│   └── generate_dark_audio.py      # WAV SFX ve BGM üretim scripti
├── lib/
│   ├── main.dart                   # Giriş noktası ve dikey ekran kilidi
│   ├── audio/sound_manager.dart    # SFX, BGM ve titreşim (haptics) yöneticisi
│   ├── engine/                     # CombatEngine, ReactionResolver ve ShopEngine
│   ├── game/arena_game.dart        # Flame 2D canlı savaş arenası ve parçacık efektleri
│   ├── models/                     # Simya şişeleri, tepkimeler, sınıflar, düşmanlar, başarımlar
│   ├── storage/progress_repository.dart # Otomatik sefer kaydı ve meta ilerleme
│   ├── theme/grimoire_theme.dart   # Gotik pirinç & parşömen renk sistemi
│   └── ui/                         # Menü, DAG harita, savaş, mağaza, kamp, sunak ve Kara Simya Kitabı
└── test/
    └── widget_smoke_test.dart      # 45 birim ve widget testi (45/45 passing)
```

---

## Geliştirme ve Derleme

**Gereksinimler:** Flutter `3.50+` (Dart `^3.14.0`), Android SDK (APK derlemek için).

```bash
git clone https://github.com/Ahmetdemirci17/simya-cantasi.git
cd simya-cantasi
flutter pub get

# Statik analiz ve birim/widget testleri (45/45 passing)
flutter analyze
flutter test -r expanded

# Android Release APK derleme
flutter build apk --release

# (Opsiyonel) Maven Central HTTP 429 hız sınırında dahili Google mirror init scripti:
# GRADLE_OPTS="-Dorg.gradle.init.script=$PWD/android/maven_mirror.init.gradle" flutter build apk --release
```

### Sanat ve Ses Dosyalarını Yeniden Üretmek İçin

```bash
python3 tools/generate_dark_art.py
python3 tools/generate_dark_audio.py
```

---

## Teknoloji Yığını

| Katman | Teknoloji |
| :--- | :--- |
| **Çatı & Dil** | Flutter, Dart (`^3.14.0`) |
| **Oyun Motoru** | Flame (`^1.38.2`) |
| **Ses & Kayıt** | `audioplayers` (`^6.8.1`), `shared_preferences` (`^2.5.6`) |
| **Varlık Hattı** | Python 2D sprite & ses üretim araçları (`tools/`) |
