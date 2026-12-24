# Simya Çantası — Kara İmbik (v2.0)

![Simya Çantası — Kara İmbik](assets/images/menu_cover.png)

**Simya Çantası: Kara İmbik**, karanlık gotik 2D çizimleri, 4 kareli animasyonlu **Flame** savaş arenası, **tur başına 3 saldırı hakkı (3 şişe kullanımı)**, **sıra bağımlı 10 pozitif kombo + 4 negatif karşı-tepkime (anti-sinerji)**, **3 kullanımda kırılan kalıcı şişe ekonomisi** ve **zaaf/direnç/bağışıklık/pasif yetenek sahibi 15 düşman** ile geliştirilmiş özgün bir **Flutter + Flame** mobil taktik simya roguelike oyunudur.

---

## Android APK İndir (v2.0.0 — En Güncel)

Android telefonunuzda doğrudan kurup oynamak için hazır derlenmiş **v2.0.0** Release APK dosyasını tek tıkla indirebilirsiniz:

- **[simya-cantasi-v2.0.0.apk — Doğrudan İndir (53.5 MB)](https://github.com/Ahmetdemirci17/simya-cantasi/raw/main/releases/simya-cantasi-v2.0.0.apk)**
- **[v2.0.0 Sürüm Notları (GitHub Release)](https://github.com/Ahmetdemirci17/simya-cantasi/releases/tag/v2.0.0)**

> **Kurulum:** APK dosyasını telefonunuza indirin, açın ve gerekirse *"Bilinmeyen kaynaklardan uygulama yüklemeye izin ver"* seçeneğini onaylayın. Paket kimliği: `com.simyacantasi.game` (dikey ekran kilitli).

---

## v2.0 Oynanış Ekran Görüntüsü

<p align="center">
  <img src="docs/gameplay.png" alt="Simya Çantası v2.0 — Canlı Savaş Ekranı (390x844)" width="320" />
</p>

---

## v2.0 Öne Çıkan Taktik Özellikler

### 1. Tur Başına 3 Saldırı Hakkı & Sıra Bağımlı Simya (10 Pozitif + 4 Karşı-Tepkime)
- **Rastgele Tıklamaya Son:** Her tur **3 Eter (3 şişe kullanım hakkı)** verilir. Önce düşmanı doğru elementle hazırlayıp sonra patlatmanız gerekir.
- **10 Pozitif Sıralı Kombo:**
  - **Su → Elektrik = ⚡ Elektro-Şok:** +15 bonus hasar + Şok (düşman saldırısı -%30 & o tur kalkan engeli)
  - **Su → Buz = 🧊 Katı Donma:** Normal düşman turunu tamamen kaybeder; Elit/Boss saldırısı -%50 düşer + +8 Kalkan
  - **Donmuş/Donuk → Ateş = 💥 Termal Kırılma:** +16 Zırh Delici + düşman kalkanının %50'si parçalanır *(3'lü kombo: Su → Buz → Ateş!)*
  - **Yağ → Ateş = 🔥 Cehennem Patlaması:** +16 hasar + 6 Yanık
  - **Zehir (≥3) → Ateş = ☣️ Gaz Patlaması:** Mevcut Zehirin 2.5× kadar anlık patlama + 3 Yanık
  - **Yağ → Zehir = 🧪 Yapışkan Asit:** Düşmanın tüm kalkanını eritir + Zehir +%60
  - **Su → Zehir = 🌫️ Zehirli Bataklık:** +4 Zehir + 2 tur Veba (düşman iyileşmesi tamamen engellenir!)
  - **Donuk/Kalkanlı → Elektrik = ⚡ Süperiletken Ark:** +13 Zırh Delici + 15 İmbik Basıncı
  - **Lanetli + Pozitif Tepkime = ✦ Yasak Rezonans:** +%35 ekstra tepkime gücü + 5 Can Çalma
  - **Yanık → Elektrik = ⚡ Plazma Kıvılcımı:** +10 hasar + turda 1 kez **+1 Bonus Eter (4. Hak!)**
- **4 Negatif Karşı-Tepkime (Anti-Sinerji Cezaları):**
  - **Ateş (Yanık) → Su = 💨 Sönme:** Düşmandaki **tüm Yanık silinir**, Su hasarı -%40 düşer, İmbik -15!
  - **Yağ → Su = 💧 Yıkanma:** Yağ akıp gider, bonus oluşmaz, İmbik -15!
  - **Yağ → Elektrik = 🚫 Yalıtım:** Elektrik hasarı -%50 düşer, Şok oluşmaz, İmbik -15!
  - **Buz (Donuk) → Zehir = ❄️ Donuk Damar:** Uygulanan Zehir yarıya düşer, İmbik -15!
- **Usta Sentez:** Aynı turda 2 pozitif tepkime patlatmak **+25 İmbik Basıncı, +10 Kalkan ve +10 Altın** kazandırır.

### 2. 3 Kullanımlık Kalıcı Şişeler (`3/3 → 0/3 Kırılır`) & Mağaza Reroll
- **7 Element, 16 Şişe:** *Ateş, Su, Elektrik, Buz, Zehir, Zift Yağı, Kan-Gölge*. Her şişe **3/3 kullanımla** gelir (*Kristal Tıpa* yadigârıyla `4/4`). Şarjlar savaşlar arasında kalıcıdır; `0/3` olunca şişe kırılır ve mağazadan yenisini almanız gerekir.
- **4×4 Deri Çanta Pasif İletkenliği & Damıtma:** Yan yana aynı element komşuları **+%15**, komşu **Rünlü Katalizör +%35** pasif destek verir (komşular şarj harcamaz). Mağazada aynı iki şişeyi üst üste sürükleyip **Damıtmak (`I → II → III`)** hem gücü artırır hem de şişeyi **tam şarjla (`3/3`)** yeniler.
- **Fener Tüccarı (6 Şişe + Reroll + İstihbarat):** Üstte **Sıradaki Düşman İstihbaratı** (Zaaf, Bağışıklık ve Pasif), altta 6 şişelik tezgâh ve her mağazada sıfırlanan **`Reroll (5g/10g/12g)`** düğmesi (*Tüccar Mührü* ile ilk Reroll ücretsiz!).
- **Kilitlenme Önlemi:** Tüm şişeler tükenirse yalnızca çanta boşken açılan **Kırık Şişe Kıvılcımı (4 Hasar)** acil saldırısı devreye girer.

### 3. 15 Çeşitli Düşman & 4 Dengeli Zorluk Seviyesi
- **15 Özgün Düşman (3 Bölüm × 5 Düşman):** Her düşmanın kendi **Zaafı (`×1.6`)**, **Direnci (`×0.5`) / Bağışıklığı** ve **Özel Pasif Yeteneği** vardır (*Malakor* Ateşten kalkan kazanır, *Cıva Sülüğü* Sudaki iyileşir, *Kıvılcım Kuklası* Elektrikle aşırı yüklenir, *Gölge Kargası Sürüsü* ilk düz vuruştan kaçar, *Vespera* son elemente direnç geliştirir, *Tutulma İmbik Efendisi* Faz II'de zaaflarını tamamen değiştirir!).
- **10 Yadigâr & 4 Zorluk:** **I. Çırak** (85 Can, uyarılar açık, 5g Reroll), **II. Simyacı** (70 Can, standart denge), **III. Yasak Üstat** (uyarılar gizli, Kül Mührü), **IV. Karanlık Tutulma** (Lanetli Karo, Kül Mührü, 2 Fazlı Zaaf Değiştiren Boss, 2× Skor).

### 4. Özgün Karanlık 2D Sanat ve Ses Üretim Hattı
- `tools/generate_dark_art.py`: **32 adet 4 kareli yatay animasyonlu sprite sheet (`1024×256`)** (16 şişe, Veba Maskeli Simyacı ve 15 düşman/boss), taş mahzen arka planı (`dungeon_bg.png`), ana menü kapağı (`menu_cover.png`) ve uygulama ikonları.
- `tools/generate_dark_audio.py`: **15 telifsiz sentezlenmiş WAV ses efekti** (`assets/audio/*.wav`), açılışta `SoundManager` tarafından bellek içine ön-yüklenir.

---

## Geliştirme ve Derleme

Gereksinimler: **Flutter 3.50+** (Dart `^3.14.0`), Android SDK (APK derlemek için).

```bash
# Bağımlılıkları yükle
flutter pub get

# Statik analiz ve birim/widget testleri (30 test)
flutter analyze
flutter test -r expanded

# Android Release APK derle
flutter build apk --release

# (Opsiyonel) Maven Central HTTP 429 hız sınırına takılırsanız dahili Google mirror init scriptini kullanın:
# GRADLE_OPTS="-Dorg.gradle.init.script=$PWD/android/maven_mirror.init.gradle" flutter build apk --release
```

### Sanat ve Ses Dosyalarını Yeniden Üretmek İçin

```bash
python3 tools/generate_dark_art.py
python3 tools/generate_dark_audio.py
```
