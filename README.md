<p align="center">
  <img src="assets/icon/app_icon.png" alt="" width="112" />
</p>

<h1 align="center">TikTok İndirici</h1>

<p align="center">Windows için toplu video indirici. TikTok başta olmak üzere YouTube, Instagram, X, Facebook ve daha pek çok site.<br/>
<i>A bulk video downloader for Windows: TikTok first, and YouTube, Instagram, X, Facebook and many more.</i></p>

Android sürümü: [tiktok-bulk-downloader-android](https://github.com/mehmettevfikcetin/tiktok-bulk-downloader-android)

## Neler yapar?

- **Toplu indirme:** Bir profilin ya da koleksiyonun bağlantısı içindeki bütün videoları getirir. İstemediklerinizin işaretini kaldırın.
- **Yapıştırmak bile gerekmez:** Tarayıcıda bir bağlantı kopyalayıp pencereye dönün, uygulama onu tanır.
- **Giriş zorunlu değil:** Herkese açık videolar için hesap gerekmez. Koleksiyonlar ve özel içerikler için uygulamanın içinden, TikTok'un kendi sayfasında giriş yapın (QR kodla da olur).
- **En yüksek kalite, isterseniz daha küçüğü:** Videolar sitenin verdiği en iyi kalitede iner (YouTube'da 4K ve üstü dahil). **Başlat**'ın üstünden daha düşük bir kalite seçebilirsiniz; tek videoda dosya boyutlarını da görürsünüz.
- **Klasörü ana ekrandan seçin:** Son kullandığınız klasörler tek tıkla açılan menüde durur.
- **Duraklatın, kapatın, sürdürün:** Liste diskte durur. Pencereyi kapatsanız da indirme saatin yanındaki simgede sürer; bilgisayar o sırada uykuya geçmez.
- **İndirileni bir daha indirmez:** Klasördeki videoları tanır, 1.x sürümlerinin indirdiklerini de.
- **Fotoğraf gönderileri:** TikTok'taki bütün resimler tam boyutta kaydedilir.
- **Güncel kalır:** İndirme motoru (yt-dlp) günde bir kez ve bir site okunamadığında kendiliğinden yenilenir. Uygulamanın yeni sürümü tek tıkla kurulur.
- **Türkçe ve İngilizce, açık ve koyu tema.**

## Kurulum

1. [Releases sayfasından](../../releases/latest) `TikTokIndirici-Kurulum-vX.Y.Z.exe` dosyasını indirip çalıştırın. Yönetici izni gerekmez.
2. Uygulama imzasız olduğu için Windows ilk seferde "Windows kişisel bilgisayarınızı korudu" diyebilir: **Ek bilgi → Yine de çalıştır**.

Windows 10 (1809) ya da yenisi, 64 bit.

**1.x sürümünden geçiş:** Eski programın indirme klasörü kendiliğinden devralınır, oradaki videolar yeniden indirilmez. Çerez dosyasına artık gerek yok.

## Klavye

| Kısayol | |
|---|---|
| `Ctrl+V` | Panodaki bağlantıyı getirir |
| `Ctrl+A` | Tümünü seçer ya da bırakır |
| `Ctrl+P` | Duraklatır, sürdürür |
| `Ctrl+O` | İndirme klasörünü açar |

## Sık sorulanlar

**Hangi siteler çalışır?**
İndirmeyi yapan [yt-dlp yüzlerce siteyi tanır](https://github.com/yt-dlp/yt-dlp/blob/master/supportedsites.md). Aralık 2026'da herkese açık videolarla denenenler: TikTok, YouTube, Instagram, X, Facebook, Pinterest, Bluesky, Streamable, Bilibili ve SoundCloud. Çalışmayanlar: TikTok dışında giriş isteyen içerikler, canlı yayınlar, Netflix gibi kopya korumalı siteler ve uygulamaları reddeden siteler (Reddit, Vimeo, Dailymotion gibi).

**Şifrem güvende mi?**
Giriş, Edge'in (yoksa Chrome'un) ayrı ve boş bir penceresinde, TikTok'un kendi sayfasında yapılır. Uygulama şifrenizi görmez; yalnızca oturum bilgisini alır, Windows'un hesabınıza ait anahtarıyla şifreleyip saklar ve yalnızca TikTok'a gönderir. Pencerenin geçici profili kapanınca silinir. **Ayarlar → Giriş bilgisini sil** ile oturum bilgisini de silebilirsiniz.

**Ayarlar nerede duruyor?**
`%LOCALAPPDATA%\TikTok Indirici`. Bir sorun olursa oradaki `log.txt` işe yarar. Uygulamayı kaldırırken bunların silinip silinmeyeceği sorulur; videolarınıza dokunulmaz.

## Development

Flutter draws the window and starts a Python process that fetches and downloads with yt-dlp; the two talk in lines of JSON ([backend.dart](lib/core/services/backend.dart), [main.py](python/main.py)). Seven files in `python/` come from the Android app and differ only in choosing the quality; [compare_with_mobile.py](tool/compare_with_mobile.py) shows how.

**Prerequisites:** Flutter 3.41.4, Visual Studio 2022 (or its Build Tools) with "Desktop development with C++", Python 3.12, [FFmpeg](https://www.gyan.dev/ffmpeg/builds/), Developer Mode of Windows switched on.

```powershell
flutter pub get
python tool/bundle_backend.py --ffmpeg C:\path\to\ffmpeg.exe
flutter run -d windows
```

**Tests**

```powershell
flutter test
pip install -r python/requirements.txt
python -m unittest discover -s test/python
```

Set `TIKTOK_INDIRICI_DATA` to a folder to try the app without touching your own settings.

**Making a release**

1. Put the newest [yt-dlp](https://pypi.org/project/yt-dlp/) into [requirements.txt](python/requirements.txt).
2. Raise `version` in `pubspec.yaml`.
3. Push a tag with the same version, e.g. `v2.0.1`. [release.yml](.github/workflows/release.yml) tests, builds and puts the setup program into a draft on the Releases page.
4. Try that file, then publish the draft. From then on the app offers it to everybody.

## License / Lisans

[MIT](LICENSE)

| Yazılım | Lisans |
|---|---|
| [yt-dlp](https://github.com/yt-dlp/yt-dlp) | Unlicense |
| [Python](https://www.python.org) | PSF License |
| [PyCryptodome](https://www.pycryptodome.org) | BSD-2-Clause / Public Domain |
| [FFmpeg](https://ffmpeg.org), [gyan.dev](https://www.gyan.dev/ffmpeg/builds/) derlemesi | GPL v3 |
| [Rubik](https://github.com/googlefonts/rubik) yazı tipi | SIL OFL 1.1 |

Bu araç kişisel arşivleme içindir. İçerik üreticilerinin haklarına ve sitelerin kullanım koşullarına uyun.
*This tool is for personal archiving. Respect the rights of creators and the terms of the sites.*
