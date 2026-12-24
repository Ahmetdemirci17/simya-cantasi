# Simya Çantası — Kara İmbik (v3.0)

![Simya Çantası — Kara İmbik](assets/images/menu_cover.png)

**Simya Çantası: Kara İmbik**, karanlık gotik 2D çizimleri, canlı parçacık efektli 4 kareli animasyonlu **Flame** savaş arenası, **çoklu düşman (2v1 / 3v1) sürü savaşları**, **3 oynanabilir Simyacı sınıfı**, **5 satırlı dallanan harita (DAG)**, **mağaza kilitleme (🔒) + nadir alan şişeleri**, **sıra bağımlı 10 pozitif kombo + 4 negatif karşı-tepkime**, **Sonsuz Mahzen (Bölüm IV+)**, **Günlük İniş**, **otomatik kayıt** ve **8 başarım** ile geliştirilmiş özgün bir **Flutter + Flame** mobil taktik simya roguelike oyunudur.

---

## Android APK İndir (v3.0.0 — En Güncel)

Android telefonunuzda doğrudan kurup oynamak için hazır derlenmiş **v3.0.0** Release APK dosyasını tek tıkla indirebilirsiniz:

- **[simya-cantasi-v3.0.0.apk — Doğrudan İndir (55.3 MB)](https://github.com/Ahmetdemirci17/simya-cantasi/raw/main/releases/simya-cantasi-v3.0.0.apk)**
- **[v3.0.0 Sürüm Notları (GitHub Release)](https://github.com/Ahmetdemirci17/simya-cantasi/releases/tag/v3.0.0)**

> **Kurulum:** APK dosyasını telefonunuza indirin, açın ve gerekirse *"Bilinmeyen kaynaklardan uygulama yüklemeye izin ver"* seçeneğini onaylayın. Paket kimliği: `com.simyacantasi.game` (dikey ekran kilitli).

---

## v3.0 Oynanış Ekran Görüntüsü

<p align="center">
  <img src="docs/gameplay.png" alt="Simya Çantası v3.0 — Fırtına Saatçisi Canlı Savaş Ekranı (390x844)" width="320" />
</p>

---

## v3.0 Öne Çıkan Yenilikler ve Taktik Sistemler

### 1. Çoklu Düşman Sürüleri (`1v1`, `2v1`, `3v1`), Mağaza Kilidi (`🔒`) & Nadir Alan Şişeleri
- **Hedef Seçimi & Sürü Savaşları:** Düşman kartlarına veya doğrudan arenadaki düşmana dokunarak hedef değiştirebilir; **Su → Elektrik** ile ıslak düşmanlar arasında sıçrayan **Zincir Yıldırım**, **Yağ → Ateş / Zehir → Ateş / Su → Zehir / Büyük Dönüşüm** ile **Alan (AoE)** hasarı ve durum etkisi yayabilirsiniz.
- **Mağaza Kilidi (`🔒`) + Reroll:** Fener Tüccarı'nda beğendiğiniz şişeleri kilitleyerek diğer tezgâh yuvalarını **Reroll** ile yenilerken kilitli ürünleri koruyabilirsiniz.
- **3 Nadir Hibrid Alan (AoE) Şişesi (`2/2 Şarj`):** *Napalm Fıçısı* (Ateş + Yağ AoE), *Veba Bombası* (Zehir + Veba AoE) ve *Fırtına Hücresi* (Su + Elektrik AoE).

### 2. 5 Satırlı Dallanan Harita, 3 Simyacı Sınıfı, Sonsuz Mahzen & Günlük İniş
- **Dallanan Harita (Slay-the-Spire Tarzı DAG):** Her bölüm 5 satır ve pirinç bağlantı yollarından oluşur; *Sürü Çatışması (`2v1`)*, *Elit Muhafız*, *Karanlık Sunak*, *Fener Kampı* (Ücretsiz +%40 Can / Tüm Şişelere +1 Şarj / Ücretsiz Damıtma) ve *Simya Sandığı* (Nadir Alan Şişesi veya Yadigâr + Altın) arasında kendi rotanızı seçersiniz.
- **3 Oynanabilir Simyacı Sınıfı:**
  - **Veba Simyacısı:** 6 temel elementle başlar, İmbik Basıncı +%10, ilk tur 2 ücretsiz Karıştır.
  - **Fırtına Saatçisi:** *Tesla Dinamosu* pasifiyle Elektro-Şok & Süperiletken +%25 hasar & +10 Basınç, +10 başlangıç altını.
  - **Kan Cerrahı:** Turda 1 kez aktif **Kan Damıtma** yeteneği (*-6 Can öde → en az şarjlı şişeye +1 Şarj & hedefe +2 Lanet*) + +8 Maks. Can.
- **Sonsuz Mahzen (Bölüm IV+):** Bölüm 3 zaferi sonrası ölçeklenen sonsuz mahzene (+%28 Can, +%18 Hasar, +%25 Altın / bölüm) inerek rekor kırabilirsiniz.
- **Günlük İniş:** Tarihe bağlı deterministik tohum (seed) ve günlük dönen 4 özel mutasyon (*İnce Cam*, *Fırtına Gecesi*, *Cömert Fener*, *Lanetli Bereket*).

### 3. Otomatik Kayıt, Karanlık Ortam Müziği, Titreşim, Rehber & 8 Başarım
- **Otomatik Kayıt & Devam Et (`▶ SEFERİNE DEVAM ET`):** Her savaş, dükkan, kamp ve sunak adımında seferiniz JSON olarak kaydedilir; çıkıp döndüğünüzde kaldığınız yerden devam edersiniz.
- **Karanlık Ortam Müziği & Haptics:** Kesintisiz döngülü karanlık zindan ambiyans müziği (`bgm_dungeon.wav`), 15 sentezlenmiş ses efekti ve ayrı Efekt / Müzik / Titreşim anahtarları.
- **İlk Savaş 3 Adımlı Rehber & Hızlı Kombo Kartı:** Savaş üst çubuğundan tek dokunuşla açılan 14 tepkimelik özet kartı + ilk savaş interaktif yönlendirmesi.
- **Sefer Sonu Raporu & 8 Başarım:** *İlk Kıvılcım, Usta Kimyager, Büyük Sentez, Kırık Cam Koleksiyoncusu, Sürü Avcısı, Ölümden Dönüş, Tutulma Fatihi, Sonsuzluğa İniş* (Kara Simya Kitabı 5. sekme).

### 4. Sıra Bağımlı 14 Simya Tepkimesi & Canlı Durum Animasyonları
- **10 Pozitif Sıralı Kombo:** *Elektro-Şok (Su → Elektrik, Zincir Yıldırım)*, *Katı Donma (Su → Buz)*, *Termal Kırılma (Donmuş → Ateş, Buz Parçaları)*, *Cehennem Patlaması (Yağ → Ateş, AoE)*, *Gaz Patlaması (Zehir → Ateş, AoE)*, *Yapışkan Asit (Yağ → Zehir)*, *Zehirli Bataklık (Su → Zehir, Veba)*, *Süperiletken Ark (Kalkanlı/Donuk → Elektrik)*, *Yasak Rezonans (Lanetli + Tepkime)*, *Plazma Kıvılcımı (Yanık → Elektrik, +1 Hak)*.
- **4 Negatif Karşı-Tepkime (Anti-Sinerji):** *Sönme (Yanık → Su)*, *Yıkanma (Yağ → Su)*, *Yalıtım (Yağ → Elektrik)*, *Donuk Damar (Buz → Zehir)*.
- **Canlı Flame 2D Efektleri:** Parabolik dönerek uçan şişeler, hedef üzerinde sürekli yaşayan durum parçacıkları (yükselen alevler, zehir baloncukları, su damlaları & gölet halkaları, yağ damlaları, buz prizması & kırılan buz parçaları, canlı elektrik arkları, dönen lanet rünü ve veba sporları), Zincir Yıldırım sıçraması ve ölüm kül dağılması.

### 5. Özgün Karanlık 2D Sanat ve Ses Üretim Hattı
- `tools/generate_dark_art.py`: **37 adet 4 kareli yatay animasyonlu sprite sheet (`1024×256`)** (19 şişe, 3 Simyacı sınıfı ve 15 düşman/boss), taş mahzen arka planı (`dungeon_bg.png`), ana menü kapağı (`menu_cover.png`) ve uygulama ikonları.
- `tools/generate_dark_audio.py`: **15 telifsiz WAV ses efekti** + **12 saniyelik kesintisiz döngülü karanlık zindan ambiyans müziği (`bgm_dungeon.wav`)**.

---

## Geliştirme ve Derleme

Gereksinimler: **Flutter 3.50+** (Dart `^3.14.0`), Android SDK (APK derlemek için).

```bash
# Bağımlılıkları yükle
flutter pub get

# Statik analiz ve birim/widget testleri (45 test)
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
