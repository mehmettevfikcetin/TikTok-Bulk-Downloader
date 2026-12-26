// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get appTitle => 'TikTok İndirici';

  @override
  String updateReady(String version) {
    return 'Sürüm $version hazır';
  }

  @override
  String get updateReadySub => 'Girişiniz ve listeniz korunur.';

  @override
  String updateReadySubSize(int size) {
    return '$size MB. Girişiniz ve listeniz korunur.';
  }

  @override
  String get updateAction => 'Güncelle';

  @override
  String updateDownloading(String version, int percent) {
    return 'Sürüm $version iniyor: %$percent';
  }

  @override
  String updateInstalling(String version) {
    return 'Sürüm $version kuruluyor';
  }

  @override
  String get updateInstallingSub =>
      'Uygulama kapanıp birazdan kendiliğinden açılır.';

  @override
  String get updateFailedDownload =>
      'Yeni sürüm indirilemedi. İnternet bağlantınızı kontrol edin; indirme kaldığı yerden sürer.';

  @override
  String get updateFailedSpace =>
      'Yeni sürüm için diskte yer yok. Biraz yer açıp yeniden deneyin.';

  @override
  String get updateFailedInstall =>
      'Kurulum açılamadı. Yeni sürümü sayfasından indirip kurabilirsiniz; ayarlarınız korunur.';

  @override
  String get updatePage => 'Sürüm sayfası';

  @override
  String appVersionSub(String version) {
    return 'Sürüm $version. Yenisine bakmak için tıklayın.';
  }

  @override
  String get appUpToDate => 'En yeni sürümü kullanıyorsunuz.';

  @override
  String get updateCheckFailed =>
      'Yeni sürüme bakılamadı. İnternet bağlantınızı kontrol edin.';

  @override
  String get later => 'Daha sonra';

  @override
  String get logIn => 'TikTok\'a giriş yap';

  @override
  String get logInShort => 'Giriş yap';

  @override
  String get logInSub =>
      'TikTok\'un kendi sayfasında, ayrı bir pencerede; şifreniz saklanmaz';

  @override
  String get loggedIn => 'Giriş yapıldı.';

  @override
  String get goOnWithoutLogin => 'Girişsiz devam et';

  @override
  String get loginLater => 'Sonradan Ayarlar\'dan giriş yapabilirsiniz.';

  @override
  String get loginWithFile => 'Başka yol: cookies.txt dosyası içe aktar';

  @override
  String get onboardingStep1Title => 'Tarayıcınıza eklentiyi kurun';

  @override
  String get onboardingStep1Body =>
      'Chrome ve Edge için \"Get cookies.txt LOCALLY\", Firefox için \"cookies.txt\".';

  @override
  String get onboardingStep2Title => 'Girişinizi dışa aktarın';

  @override
  String get onboardingStep2Body =>
      'Aynı tarayıcıda tiktok.com\'a giriş yapın. O sayfadayken eklentinin simgesine tıklayıp dosyayı kaydedin.';

  @override
  String get openAddonPage => 'Firefox';

  @override
  String get onboardingStep3Title => 'Dosyayı buraya alın';

  @override
  String get onboardingStep3Body =>
      'Dosya girişinizin yerine geçer. İçe aktardıktan sonra silin, kimseyle paylaşmayın.';

  @override
  String get importing => 'İçe aktarılıyor…';

  @override
  String get importCookieFile => 'Çerez Dosyasını İçe Aktar';

  @override
  String couldNotOpenUrl(String url) {
    return '$url açılamadı';
  }

  @override
  String get noFileSelected => 'Dosya seçilmedi.';

  @override
  String importFailed(String error) {
    return 'İçe aktarma başarısız: $error';
  }

  @override
  String get cookiesOkNoAge => 'Giriş yapıldı';

  @override
  String cookiesOkWithAge(int days) {
    return 'Giriş yapıldı (${days}g)';
  }

  @override
  String get cookiesAgingNoAge => 'Giriş eskiyor';

  @override
  String cookiesAgingWithAge(int days) {
    return 'Giriş eskiyor (${days}g)';
  }

  @override
  String get cookiesExpiredNoAge =>
      'Giriş eski — sorun olursa yeniden giriş yapın';

  @override
  String cookiesExpiredWithAge(int days) {
    return 'Giriş eski (${days}g) — sorun olursa yeniden giriş yapın';
  }

  @override
  String get noCookiesImported => 'Giriş yapılmadı';

  @override
  String failedToStartDownloads(String error) {
    return 'İndirmeler başlatılamadı: $error';
  }

  @override
  String cancelFailed(String error) {
    return 'İptal başarısız: $error';
  }

  @override
  String get reimportCookieTitle => 'cookies.txt içe aktar';

  @override
  String get reimportCookieSubtitle => 'Girişi bir tarayıcıdan alır';

  @override
  String get openSettingsAction => 'Ayarları Aç';

  @override
  String get cookiesImported => 'Çerezler içe aktarıldı.';

  @override
  String reimportFailed(String error) {
    return 'Yeniden içe aktarma başarısız: $error';
  }

  @override
  String get settingsTooltip => 'Ayarlar';

  @override
  String get singleVideoNotice =>
      'Bu bağlantı tek bir gönderiye ait. Toplu indirmek için bir koleksiyonun ya da profilin bağlantısını kullanın.';

  @override
  String get noVideosFoundTitle => 'Video bulunamadı';

  @override
  String get noVideosFoundBody =>
      'Bu bağlantıda video bulunamadı. Liste özelse ya da bir koleksiyonsa TikTok\'a giriş yapmanız gerekebilir.';

  @override
  String get noVideosYetTitle => 'Bir video bağlantısıyla başlayın';

  @override
  String get noVideosYetBody =>
      'Bir bağlantı kopyalayıp bu pencereye dönün ya da Ctrl+V\'ye basın. Profil ve koleksiyonlar da olur, YouTube ve Instagram gibi başka siteler de.';

  @override
  String get urlInputLabel => 'Video bağlantısı';

  @override
  String get urlInputHint => 'https://www.tiktok.com/@kullanici/collection/…';

  @override
  String get fetchLinks => 'Bağlantıları Getir';

  @override
  String get fetchConnecting => 'Bağlanılıyor…';

  @override
  String fetchFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count video bulundu…',
    );
    return '$_temp0';
  }

  @override
  String videosFetched(int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total video alındı',
    );
    return '$_temp0';
  }

  @override
  String doneOverTotal(int completed, int total) {
    return '$completed/$total';
  }

  @override
  String startButton(int total) {
    return 'Başlat ($total)';
  }

  @override
  String get pause => 'Duraklat';

  @override
  String get stopping => 'Durduruluyor…';

  @override
  String get cancel => 'İptal';

  @override
  String retryAllFailed(int count) {
    return 'Başarısızları Dene ($count)';
  }

  @override
  String get selectAll => 'Tümünü seç';

  @override
  String selectedOfTotal(int selected, int total) {
    return '$selected/$total seçili';
  }

  @override
  String get errorCopiedToClipboard => 'Hata panoya kopyalandı';

  @override
  String get retry => 'Yeniden Dene';

  @override
  String get resume => 'Devam Et';

  @override
  String queueStopped(String reason) {
    return 'İndirme durduruldu, kalan videolar denenmedi. $reason';
  }

  @override
  String get copy => 'Kopyala';

  @override
  String get viewFullError => 'Tüm hatayı görüntüle';

  @override
  String get errorScreenTitle => 'Hata';

  @override
  String get unknownError => 'Bilinmeyen hata';

  @override
  String get errorBadCookies => 'Giriş bilgisi okunamadı. Yeniden giriş yapın.';

  @override
  String get errorNetwork =>
      'İnternet bağlantısı kurulamadı. Bağlantınızı kontrol edip tekrar deneyin.';

  @override
  String get errorLoginRequired =>
      'Bu içerik özel ya da giriş gerektiriyor. Erişimi olan bir hesapla giriş yapın.';

  @override
  String get errorNotFound =>
      'İçerik bulunamadı. Silinmiş olabilir ya da bağlantı hatalı.';

  @override
  String get errorRegionBlocked =>
      'Site bu içeriği vermiyor. Silinmiş ya da bulunduğunuz bölgede veya ağda engelli olabilir.';

  @override
  String get errorRejected =>
      'TikTok isteği reddetti. Biraz bekleyip tekrar deneyin; sorun sürerse yeniden giriş yapın.';

  @override
  String get errorUnsupported =>
      'Bu bağlantı desteklenmiyor. Videonun kendi sayfasının bağlantısını deneyin.';

  @override
  String get errorExtractionFailed =>
      'TikTok sayfası okunamadı. Yeniden giriş yapın ya da biraz sonra deneyin; motor kendiliğinden güncellenir.';

  @override
  String get errorSaveFailed =>
      'Video indirildi ama klasöre kaydedilemedi. Diskte yer olduğunu ve klasörün yerinde durduğunu kontrol edin.';

  @override
  String get errorUpdateFailed =>
      'Motor güncellenemedi. İnternet bağlantınızı kontrol edip tekrar deneyin.';

  @override
  String errorUnexpected(String detail) {
    return 'Beklenmeyen hata: $detail';
  }

  @override
  String get sectionCookies => 'TikTok girişi';

  @override
  String get sectionDownloadLocation => 'İndirme konumu';

  @override
  String get sectionAbout => 'Hakkında';

  @override
  String get sectionAppearance => 'Görünüm';

  @override
  String get reimportCookiesItem => 'cookies.txt içe aktar';

  @override
  String get reimportCookiesItemSub => 'Girişi bir tarayıcıdan alır';

  @override
  String get clearCookies => 'Giriş bilgisini sil';

  @override
  String get downloadLocationBody => 'Klasörü açmak için tıklayın';

  @override
  String get aboutAppName => 'TikTok İndirici';

  @override
  String get engine => 'Motor';

  @override
  String engineSub(String version) {
    return 'yt-dlp $version. Kendiliğinden güncellenir; hemen bakmak için tıklayın.';
  }

  @override
  String get engineUpToDate => 'Motor zaten güncel.';

  @override
  String get clearCookiesDialogTitle => 'Giriş bilgisi silinsin mi?';

  @override
  String get clearCookiesDialogBody =>
      'Giriş bilgisi bu uygulamadan silinir ve başlangıç ekranına dönersiniz. Herkese açık içerikler yine indirilebilir. İndirdiğiniz dosyalar etkilenmez.';

  @override
  String get clear => 'Sil';

  @override
  String clearCookiesFailed(String error) {
    return 'Giriş bilgisi silinemedi: $error';
  }

  @override
  String get language => 'Dil';

  @override
  String get languageTurkish => 'Türkçe';

  @override
  String get languageEnglish => 'English';

  @override
  String get statusSaved => 'Kaydedildi';

  @override
  String get statusSkipped => 'Zaten vardı';

  @override
  String get statusFailed => 'Başarısız';

  @override
  String get statusCancelled => 'İptal edildi';

  @override
  String get statusDownloading => 'İndiriliyor';

  @override
  String get statusWaitingNetwork => 'İnternet bekleniyor';

  @override
  String get statusPaused => 'Duraklatıldı';

  @override
  String get statusQueued => 'Sıraya alındı';

  @override
  String get statusDone => 'Tamamlandı';

  @override
  String get paste => 'Yapıştır';

  @override
  String get clipboardHasNoLink => 'Panoda bağlantı yok.';

  @override
  String get videosSaved => 'video kaydedildi';

  @override
  String countSkipped(int count) {
    return '$count zaten vardı';
  }

  @override
  String countFailed(int count) {
    return '$count başarısız';
  }

  @override
  String get openDownloads => 'İndirilenleri aç';

  @override
  String openDownloadsYourself(String folder) {
    return 'Klasör açılamadı: $folder';
  }

  @override
  String get fileNotFound =>
      'Dosya bulunamadı. Silinmiş ya da başka bir klasöre taşınmış olabilir.';

  @override
  String get notDownloadedTitle => 'İndirilemedi';

  @override
  String get howItWorks => 'Nasıl kullanılır?';

  @override
  String get howItWorksSub => 'Kısa alıştırmayı yeniden açar';

  @override
  String get skip => 'Atla';

  @override
  String get next => 'Devam';

  @override
  String get close => 'Kapat';

  @override
  String get tourShareTitle => 'Bağlantıyı kopyalayın';

  @override
  String get tourShareBody =>
      'Beğendiğiniz videoda Paylaş\'a, sonra Bağlantıyı kopyala\'ya tıklayın. Burada deneyebilirsiniz.';

  @override
  String get tourShareDoneTitle => 'Yapıştırmanız gerekmez';

  @override
  String get tourShareDoneBody =>
      'Bu pencereye döndüğünüzde uygulama kopyaladığınız bağlantıyı tanır. Bir profilin ya da koleksiyonun bağlantısı, içindeki bütün videoları getirir. Başka siteler de olur.';

  @override
  String get tourShareButton => 'Paylaş';

  @override
  String get tourPickTitle => 'İstediklerinizi seçin';

  @override
  String get tourPickBody =>
      'Kapaklara tıklayarak seçin ya da çıkarın, sonra Başlat\'a tıklayın.';

  @override
  String get tourRunTitle => 'Kapaklar renkleniyor';

  @override
  String get tourRunBody =>
      'Renk yükseldikçe video iniyor. Gerçek indirmede pencereyi kapatabilirsiniz; indirme saatin yanındaki simgede sürer.';

  @override
  String get tourDoneTitle => 'Hepsi bu kadar';

  @override
  String get tourDoneBody =>
      'Dosyalar İndirilenler\'deki TikTok Downloader klasörüne kaydedilir; klasörü Ayarlar\'dan değiştirebilirsiniz. Kaydedilen bir kapağa tıklarsanız video açılır.';

  @override
  String get loginTitle => 'Giriş yapmanız gerekiyor mu?';

  @override
  String get loginNotNeeded => 'Girişsiz';

  @override
  String get loginNotNeededBody =>
      'Herkese açık videolar, fotoğraf gönderileri ve profiller';

  @override
  String get loginNeeded => 'Girişle';

  @override
  String get loginNeededBody =>
      'Bunlara ek olarak koleksiyonlar ve yalnızca sizin hesabınızın görebildiği içerikler';

  @override
  String get sectionFeel => 'Ses';

  @override
  String get sounds => 'Sesler';

  @override
  String get soundsSub => 'Seçerken, başlarken ve bitince';

  @override
  String get theme => 'Tema';

  @override
  String get themeSystem => 'Windows gibi';

  @override
  String get themeLight => 'Açık';

  @override
  String get themeDark => 'Koyu';

  @override
  String get licenses => 'Açık kaynak lisansları';

  @override
  String get noVideosFoundBodyOther => 'Bu bağlantıda video bulunamadı.';

  @override
  String get pasteLinkFirst => 'Önce bir video bağlantısı yapıştırın.';

  @override
  String get notALink => 'Bu metinde bağlantı yok.';

  @override
  String get fetchUpdating => 'Motor güncelleniyor, sonra yeniden denenecek…';

  @override
  String get clearList => 'Temizle';

  @override
  String clearListFailed(String error) {
    return 'Liste temizlenemedi: $error';
  }

  @override
  String get errorExtractionFailedOther =>
      'Site okunamadı. Biraz sonra yeniden deneyin; motor kendiliğinden güncellenir.';

  @override
  String get errorRejectedOther =>
      'Site isteği reddetti. Biraz bekleyip tekrar deneyin. Bazı siteler uygulamaların indirmesine izin vermiyor.';

  @override
  String get errorLoginRequiredOther =>
      'Bu içerik özel ya da site giriş istiyor. Bu uygulamada yalnızca TikTok hesabıyla giriş yapılabiliyor.';

  @override
  String get errorLive =>
      'Canlı yayınlar indirilemez. Yayın bitince kaydını deneyin.';

  @override
  String get errorDrm =>
      'Bu site videolarını kopya korumasıyla yayınlıyor, indirilemez.';

  @override
  String get loginWindowOpen =>
      'Açılan pencerede TikTok\'a giriş yapın. Bitince pencere kendiliğinden kapanır.';

  @override
  String get loginFailed =>
      'Giriş penceresi açılamadı. Bunun için Microsoft Edge ya da Google Chrome gerekiyor.';

  @override
  String get openChromeStore => 'Chrome ve Edge';

  @override
  String get clipboardLink => 'Panoda bir bağlantı var';

  @override
  String get clipboardFetch => 'Getir';

  @override
  String get changeFolder => 'Değiştir';

  @override
  String folderChanged(String folder) {
    return 'Videolar artık buraya kaydedilecek: $folder';
  }

  @override
  String get folderBusy => 'İndirme sürerken klasör değiştirilemez.';

  @override
  String folderFailed(String error) {
    return 'Klasör kullanılamıyor: $error';
  }

  @override
  String oldFolderFound(String folder, int count) {
    return 'Eski programın klasörüyle devam ediliyor: $folder. Oradaki $count video yeniden indirilmeyecek.';
  }

  @override
  String engineUpdated(String version) {
    return 'Motor güncellendi: yt-dlp $version';
  }

  @override
  String get tourCopyLink => 'Bağlantıyı kopyala';

  @override
  String get trayOpen => 'Aç';

  @override
  String get trayQuit => 'Çık';

  @override
  String get trayWorkingTitle => 'İndirme sürüyor';

  @override
  String get trayWorkingText => 'Pencereyi açmak için bu simgeye tıklayın.';

  @override
  String get notifyDone => 'İndirme bitti';

  @override
  String notifyDoneText(int saved) {
    return '$saved video kaydedildi';
  }

  @override
  String notifyFailedText(int saved, int failed) {
    return '$saved video kaydedildi, $failed indirilemedi';
  }

  @override
  String get notifyStopped => 'İndirme durdu';

  @override
  String folderTooltip(String folder) {
    return 'İndirme klasörü: $folder';
  }

  @override
  String get folderOther => 'Başka klasör seç…';

  @override
  String get folderOpen => 'Klasörü aç';

  @override
  String get qualityBest => 'En yüksek kalite';

  @override
  String qualityBestIs(String quality) {
    return 'En yüksek kalite ($quality)';
  }

  @override
  String qualityAtMost(String quality) {
    return 'En fazla $quality';
  }
}
