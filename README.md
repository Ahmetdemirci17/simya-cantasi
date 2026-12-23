# Simya Çantası — Kara İmbik

![Simya Çantası — Kara İmbik](assets/images/menu_cover.png)

**Simya Çantası: Kara İmbik**, karanlık gotik 2D çizimleri, 4 kareli animasyonlu **Flame** savaş arenası, **4×4 deri simya çantasında tamamen sıra tabanlı zincirleme tepkime stratejisi** ve 4 mekanik açıdan farklı zorluk seviyesiyle geliştirilmiş özgün bir **Flutter + Flame** mobil roguelike oyunudur.

---

## Android APK İndir (v1.0.0)

Android telefonunuzda doğrudan kurup oynamak için hazır derlenmiş Release APK dosyasını tek tıkla indirebilirsiniz:

- **[simya-cantasi-v1.0.0.apk — Doğrudan İndir (52.2 MB)](https://github.com/Ahmetdemirci17/simya-cantasi/raw/main/releases/simya-cantasi-v1.0.0.apk)**
- **[v1.0.0 Sürüm Notları (GitHub Release)](https://github.com/Ahmetdemirci17/simya-cantasi/releases/tag/v1.0.0)**

> **Kurulum:** APK dosyasını telefonunuza indirin, açın ve gerekirse *"Bilinmeyen kaynaklardan uygulama yüklemeye izin ver"* seçeneğini onaylayın. Paket kimliği: `com.simyacantasi.game` (dikey ekran kilitli).

---

## Oynanış Ekran Görüntüsü

<p align="center">
  <img src="docs/gameplay.png" alt="Simya Çantası — Canlı Savaş Ekranı (390x844)" width="320" />
</p>

---

## Öne Çıkan Özellikler

### 1. Önizle → Ateşle Sıra Tabanlı Zincirleme Tepkime Motoru
- **4×4 Deri Simya Çantası:** Eşyalar komşu hücrelerdeki iletkenlik yönlerine (`4-Yön`, `Yatay`, `Dikey`) göre birbirini tetikler (BFS dalga yayılımı, tek zincirde en fazla 6 eşya).
- **Tam Bilgi & Sıfır Sürpriz:** Bir eşyaya dokunduğunuzda tetiklenecek tüm zincir adımları (`1`, `2`, `3`...), oluşacak tepkimeler, toplam hasar/kalkan/iyileşme ve **İmbik Basıncı** canlı olarak önizlenir; onayladığınızda zincir ateşlenir.
- **Savaş İçi Ücretsiz Karıştır (Swap):** Her turda 1 kez iki çanta yuvasının yerini bedelsiz değiştirerek ölümcül zincirler kurabilirsiniz.
- **Büyük Dönüşüm (Magnum Opus):** Tepkimelerle dolan Kara İmbik `%100` basınca ulaştığında yüksek alan hasarı ve tüm düşmanlara **Yanık** ile **Lanet** uygulayan nihai ritüeli tetikleyebilirsiniz.

### 2. 6 Element, 12 Birleştirilebilir Eşya ve 7 Kara Simya Tepkimesi
- **6 Element:** *Kül Ateşi*, *Cıva*, *Zehir Özü*, *Ayaz Kristali*, *Kan Taşı*, *Kıvılcım*
- **12 Birleştirilebilir Eşya (`I → II → III`):** Fener Tüccarı ve kamp ekranlarında aynı tür/seviye eşyaları sürükleyip üst üste bırakarak **Damıtma** yapın ve etkilerini güçlendirin.
- **7 Kara Simya Tepkimesi + Simya Rezonansı:**
  - *Haşlayan Buhar* (Ateş + Cıva)
  - *Yapışkan Asit* (Cıva + Zehir)
  - *Kızıl Yıldırım* (Kan + Kıvılcım — turda 1 kez +1 Eter iadesi)
  - *Kara Ayaz* (Cıva + Ayaz)
  - *Veba Sisi* (Zehir + Ayaz)
  - *Cehennem Alevi* (Ateş + Zehir)
  - *Süperiletken Şok* (Ayaz + Kıvılcım)
  - *Simya Rezonansı* (Aynı elementlerin uyumlu komşuluğu)

### 3. 3 Perdeli Karanlık İniş, Yadigârlar ve 4 Zorluk Seviyesi
- **3 Perde / 12 Düğüm:** Savaşlar, Elit karşılaşmalar, Fener Tüccarı (satın alma, %55 iadeli satış, yenileme, dinlenme, Lanetli Karo arındırma), 6 farklı Sunak olayı ve 3 bölüm Boss'u.
- **8 Yadigâr (Relic):** Oyun tarzınızı şekillendiren pasif simya kalıntıları.
- **4 Mekanik Açıdan Farklı Zorluk Seviyesi:**
  1. **I. Çırak** — Dengeli başlangıç ve öğrenme temposu.
  2. **II. Simyacı** — Standart kara simya meydan okuması.
  3. **III. Yasak Üstat** — Çanta yuvalarını kilitleyen **Kül Mührü** mekaniği.
  4. **IV. Karanlık Tutulma** — **Lanetli Karo** tehlikesi ve **2 Fazlı Tutulma Boss'u**.

### 4. Özgün Karanlık 2D Sanat ve Ses Üretim Hattı
- `tools/generate_dark_art.py`: **25 adet 4 kareli yatay animasyonlu sprite sheet (`1024×256`)** (12 eşya, Veba Maskeli Simyacı ve 12 düşman/boss), taş mahzen arka planı (`dungeon_bg.png`), ana menü kapağı (`menu_cover.png`) ve uygulama ikonları.
- `tools/generate_dark_audio.py`: 12 telifsiz sentezlenmiş WAV ses efekti (`assets/audio/*.wav`), açılışta `SoundManager` tarafından bellek içine ön-yüklenir.

---

## Geliştirme ve Derleme

Gereksinimler: **Flutter 3.50+** (Dart `^3.14.0`), Android SDK (APK derlemek için).

```bash
# Bağımlılıkları yükle
flutter pub get

# Statik analiz ve birim/widget testleri (17 test)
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

---

## Proje Yapısı

```text
simya_cantasi/
├── assets/
│   ├── audio/                # 12 sentezlenmiş WAV ses efekti
│   └── images/               # 25 adet 4 kareli sprite sheet + arka planlar + kapak
├── docs/
│   └── gameplay.png          # Canlı mobil oynanış ekran görüntüsü
├── lib/
│   ├── audio/                # Bellek içi ön-yüklemeli SoundManager
│   ├── engine/               # Saf Dart tepkime, savaş ve dükkan motorları
│   ├── game/                 # Flame 2D savaş arenası (ArenaGame)
│   ├── models/               # Elementler, eşyalar, tepkimeler, yadigârlar, zorluklar
│   └── ui/                   # Menü, İniş Haritası, Savaş, 4x4 Çanta, Tüccar, Sunak, Kara Simya Kitabı
├── releases/
│   └── simya-cantasi-v1.0.0.apk
├── test/                     # Tepkime motoru birim testleri & widget duman testleri
└── tools/                    # Karanlık 2D sanat ve WAV ses üretim betikleri
```
