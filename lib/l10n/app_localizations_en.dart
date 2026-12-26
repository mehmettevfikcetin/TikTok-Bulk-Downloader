// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'TikTok Downloader';

  @override
  String updateReady(String version) {
    return 'Version $version is ready';
  }

  @override
  String get updateReadySub => 'Your login and your list are kept.';

  @override
  String updateReadySubSize(int size) {
    return '$size MB. Your login and your list are kept.';
  }

  @override
  String get updateAction => 'Update';

  @override
  String updateDownloading(String version, int percent) {
    return 'Downloading version $version: $percent%';
  }

  @override
  String updateInstalling(String version) {
    return 'Installing version $version';
  }

  @override
  String get updateInstallingSub =>
      'The app closes and opens again by itself in a moment.';

  @override
  String get updateFailedDownload =>
      'The new version could not be downloaded. Check your internet connection; the download goes on where it stopped.';

  @override
  String get updateFailedSpace =>
      'There is no room for the new version on the disk. Free some space and try again.';

  @override
  String get updateFailedInstall =>
      'The installation could not be opened. You can download the new version from its page and install it; your settings are kept.';

  @override
  String get updatePage => 'Version page';

  @override
  String appVersionSub(String version) {
    return 'Version $version. Click to look for a newer one.';
  }

  @override
  String get appUpToDate => 'You are using the newest version.';

  @override
  String get updateCheckFailed =>
      'Could not look for a new version. Check your internet connection.';

  @override
  String get later => 'Later';

  @override
  String get logIn => 'Log in to TikTok';

  @override
  String get logInShort => 'Log in';

  @override
  String get logInSub =>
      'On TikTok\'s own page in a window of its own; your password is not stored';

  @override
  String get loggedIn => 'Logged in.';

  @override
  String get goOnWithoutLogin => 'Go on without a login';

  @override
  String get loginLater => 'You can log in later from the settings.';

  @override
  String get loginWithFile => 'Other way: import a cookies.txt file';

  @override
  String get onboardingStep1Title => 'Install the extension in your browser';

  @override
  String get onboardingStep1Body =>
      '\"Get cookies.txt LOCALLY\" for Chrome and Edge, \"cookies.txt\" for Firefox.';

  @override
  String get onboardingStep2Title => 'Export your login';

  @override
  String get onboardingStep2Body =>
      'Log in to tiktok.com in the same browser. On that page, click the icon of the extension and save the file.';

  @override
  String get openAddonPage => 'Firefox';

  @override
  String get onboardingStep3Title => 'Bring the file here';

  @override
  String get onboardingStep3Body =>
      'The file is as good as your login. Delete it after importing it, and do not share it.';

  @override
  String get importing => 'Importing…';

  @override
  String get importCookieFile => 'Import Cookie File';

  @override
  String couldNotOpenUrl(String url) {
    return 'Could not open $url';
  }

  @override
  String get noFileSelected => 'No file selected.';

  @override
  String importFailed(String error) {
    return 'Import failed: $error';
  }

  @override
  String get cookiesOkNoAge => 'Logged in';

  @override
  String cookiesOkWithAge(int days) {
    return 'Logged in (${days}d)';
  }

  @override
  String get cookiesAgingNoAge => 'The login is getting old';

  @override
  String cookiesAgingWithAge(int days) {
    return 'The login is getting old (${days}d)';
  }

  @override
  String get cookiesExpiredNoAge =>
      'The login is old — log in again if something fails';

  @override
  String cookiesExpiredWithAge(int days) {
    return 'The login is old (${days}d) — log in again if something fails';
  }

  @override
  String get noCookiesImported => 'Not logged in';

  @override
  String failedToStartDownloads(String error) {
    return 'Failed to start downloads: $error';
  }

  @override
  String cancelFailed(String error) {
    return 'Cancel failed: $error';
  }

  @override
  String get reimportCookieTitle => 'Import cookies.txt';

  @override
  String get reimportCookieSubtitle => 'Takes the login from a browser instead';

  @override
  String get openSettingsAction => 'Open Settings';

  @override
  String get cookiesImported => 'Cookies imported.';

  @override
  String reimportFailed(String error) {
    return 'Re-import failed: $error';
  }

  @override
  String get settingsTooltip => 'Settings';

  @override
  String get singleVideoNotice =>
      'This link leads to a single post. To download many at once, use the link of a collection or profile.';

  @override
  String get noVideosFoundTitle => 'No videos found';

  @override
  String get noVideosFoundBody =>
      'No videos were found behind this link. If the list is private or a collection, you may have to log in to TikTok.';

  @override
  String get noVideosYetTitle => 'Start with a video link';

  @override
  String get noVideosYetBody =>
      'Copy a link and come back to this window, or press Ctrl+V. Profiles and collections work too, and so do other sites such as YouTube and Instagram.';

  @override
  String get urlInputLabel => 'Video link';

  @override
  String get urlInputHint => 'https://www.tiktok.com/@user/collection/…';

  @override
  String get fetchLinks => 'Fetch Links';

  @override
  String get fetchConnecting => 'Connecting…';

  @override
  String fetchFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count videos found…',
      one: '$count video found…',
    );
    return '$_temp0';
  }

  @override
  String videosFetched(int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total videos fetched',
      one: '$total video fetched',
    );
    return '$_temp0';
  }

  @override
  String doneOverTotal(int completed, int total) {
    return '$completed/$total';
  }

  @override
  String startButton(int total) {
    return 'Start ($total)';
  }

  @override
  String get pause => 'Pause';

  @override
  String get stopping => 'Stopping…';

  @override
  String get cancel => 'Cancel';

  @override
  String retryAllFailed(int count) {
    return 'Retry failed ($count)';
  }

  @override
  String get selectAll => 'Select all';

  @override
  String selectedOfTotal(int selected, int total) {
    return '$selected/$total selected';
  }

  @override
  String get errorCopiedToClipboard => 'Error copied to clipboard';

  @override
  String get retry => 'Retry';

  @override
  String get resume => 'Continue';

  @override
  String queueStopped(String reason) {
    return 'Downloading stopped; the remaining videos were not tried. $reason';
  }

  @override
  String get copy => 'Copy';

  @override
  String get viewFullError => 'View full error';

  @override
  String get errorScreenTitle => 'Error';

  @override
  String get unknownError => 'Unknown error';

  @override
  String get errorBadCookies => 'The login could not be read. Log in again.';

  @override
  String get errorNetwork =>
      'Could not connect to the internet. Check your connection and try again.';

  @override
  String get errorLoginRequired =>
      'This content is private or needs a login. Log in with an account that has access.';

  @override
  String get errorNotFound =>
      'Content not found. It may have been deleted, or the link is wrong.';

  @override
  String get errorRegionBlocked =>
      'The site does not provide this content. It may be deleted, or blocked for your region or network.';

  @override
  String get errorRejected =>
      'TikTok refused the request. Wait a little and try again; if it keeps happening, log in again.';

  @override
  String get errorUnsupported =>
      'This link is not supported. Try the link of the video\'s own page.';

  @override
  String get errorExtractionFailed =>
      'The TikTok page could not be read. Log in again, or try again later; the engine updates itself.';

  @override
  String get errorSaveFailed =>
      'The video was downloaded but could not be saved to the folder. Check that there is space on the disk and that the folder is still there.';

  @override
  String get errorUpdateFailed =>
      'The engine could not be updated. Check your internet connection and try again.';

  @override
  String errorUnexpected(String detail) {
    return 'Unexpected error: $detail';
  }

  @override
  String get sectionCookies => 'TikTok login';

  @override
  String get sectionDownloadLocation => 'Download location';

  @override
  String get sectionAbout => 'About';

  @override
  String get sectionAppearance => 'Appearance';

  @override
  String get reimportCookiesItem => 'Import cookies.txt';

  @override
  String get reimportCookiesItemSub => 'Takes the login from a browser instead';

  @override
  String get clearCookies => 'Delete login';

  @override
  String get downloadLocationBody => 'Click to open the folder';

  @override
  String get aboutAppName => 'TikTok Downloader';

  @override
  String get engine => 'Engine';

  @override
  String engineSub(String version) {
    return 'yt-dlp $version. Updates itself; click to look now.';
  }

  @override
  String get engineUpToDate => 'The engine is already up to date.';

  @override
  String get clearCookiesDialogTitle => 'Delete the login?';

  @override
  String get clearCookiesDialogBody =>
      'The login is deleted from this app and you return to the start screen. Public content can still be downloaded. Your downloaded files are not affected.';

  @override
  String get clear => 'Delete';

  @override
  String clearCookiesFailed(String error) {
    return 'The login could not be deleted: $error';
  }

  @override
  String get language => 'Language';

  @override
  String get languageTurkish => 'Türkçe';

  @override
  String get languageEnglish => 'English';

  @override
  String get statusSaved => 'Saved';

  @override
  String get statusSkipped => 'Already saved';

  @override
  String get statusFailed => 'Failed';

  @override
  String get statusCancelled => 'Cancelled';

  @override
  String get statusDownloading => 'Downloading';

  @override
  String get statusWaitingNetwork => 'Waiting for internet';

  @override
  String get statusPaused => 'Paused';

  @override
  String get statusQueued => 'Queued';

  @override
  String get statusDone => 'Done';

  @override
  String get paste => 'Paste';

  @override
  String get clipboardHasNoLink => 'There is no link on the clipboard.';

  @override
  String get videosSaved => 'videos saved';

  @override
  String countSkipped(int count) {
    return '$count already saved';
  }

  @override
  String countFailed(int count) {
    return '$count failed';
  }

  @override
  String get openDownloads => 'Open downloads';

  @override
  String openDownloadsYourself(String folder) {
    return 'The folder could not be opened: $folder';
  }

  @override
  String get fileNotFound =>
      'The file was not found. It may have been deleted or moved to another folder.';

  @override
  String get notDownloadedTitle => 'Not downloaded';

  @override
  String get howItWorks => 'How does it work?';

  @override
  String get howItWorksSub => 'Opens the short exercise again';

  @override
  String get skip => 'Skip';

  @override
  String get next => 'Continue';

  @override
  String get close => 'Close';

  @override
  String get tourShareTitle => 'Copy the link';

  @override
  String get tourShareBody =>
      'On a video you like, click Share and then Copy link. You can try it here.';

  @override
  String get tourShareDoneTitle => 'No need to paste';

  @override
  String get tourShareDoneBody =>
      'When you come back to this window, the app knows the link you copied. The link of a profile or collection brings all of its videos. Other sites work too.';

  @override
  String get tourShareButton => 'Share';

  @override
  String get tourPickTitle => 'Choose what you want';

  @override
  String get tourPickBody =>
      'Click covers to choose them or leave them out, then click Start.';

  @override
  String get tourRunTitle => 'The covers get their colour';

  @override
  String get tourRunBody =>
      'As the colour rises, the video comes in. In a real download you can close the window; it goes on from the icon next to the clock.';

  @override
  String get tourDoneTitle => 'That is all';

  @override
  String get tourDoneBody =>
      'The files are saved in the folder TikTok Downloader of your downloads; you can change it in the settings. Click a saved cover to open its video.';

  @override
  String get loginTitle => 'Do you need to log in?';

  @override
  String get loginNotNeeded => 'Without a login';

  @override
  String get loginNotNeededBody => 'Public videos, photo posts and profiles';

  @override
  String get loginNeeded => 'With a login';

  @override
  String get loginNeededBody =>
      'Collections as well, and everything that only your account can see';

  @override
  String get sectionFeel => 'Sound';

  @override
  String get sounds => 'Sounds';

  @override
  String get soundsSub => 'When choosing, starting and finishing';

  @override
  String get theme => 'Theme';

  @override
  String get themeSystem => 'Like Windows';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get licenses => 'Open source licences';

  @override
  String get noVideosFoundBodyOther => 'No videos were found behind this link.';

  @override
  String get pasteLinkFirst => 'Paste a video link first.';

  @override
  String get notALink => 'There is no link in this text.';

  @override
  String get fetchUpdating => 'Updating the engine, then trying again…';

  @override
  String get clearList => 'Clear';

  @override
  String clearListFailed(String error) {
    return 'The list could not be cleared: $error';
  }

  @override
  String get errorExtractionFailedOther =>
      'The site could not be read. Try again later; the engine updates itself.';

  @override
  String get errorRejectedOther =>
      'The site refused the request. Wait a little and try again. Some sites do not let apps download.';

  @override
  String get errorLoginRequiredOther =>
      'This content is private, or the site asks for a login. In this app you can only log in to TikTok.';

  @override
  String get errorLive =>
      'Live streams cannot be downloaded. Try the recording once it is over.';

  @override
  String get errorDrm =>
      'This site protects its videos against copying, so they cannot be downloaded.';

  @override
  String get loginWindowOpen =>
      'Log in to TikTok in the window that opens. It closes by itself when you are done.';

  @override
  String get loginFailed =>
      'The login window could not be opened. It needs Microsoft Edge or Google Chrome.';

  @override
  String get openChromeStore => 'Chrome and Edge';

  @override
  String get clipboardLink => 'There is a link on the clipboard';

  @override
  String get clipboardFetch => 'Fetch';

  @override
  String get changeFolder => 'Change';

  @override
  String folderChanged(String folder) {
    return 'Videos are now saved to $folder';
  }

  @override
  String get folderBusy =>
      'The folder cannot be changed while downloads are running.';

  @override
  String folderFailed(String error) {
    return 'The folder cannot be used: $error';
  }

  @override
  String oldFolderFound(String folder, int count) {
    return 'Going on with the folder of the old program: $folder. The $count videos in it will not be downloaded again.';
  }

  @override
  String engineUpdated(String version) {
    return 'Engine updated: yt-dlp $version';
  }

  @override
  String get tourCopyLink => 'Copy link';

  @override
  String get trayOpen => 'Open';

  @override
  String get trayQuit => 'Quit';

  @override
  String get trayWorkingTitle => 'The download goes on';

  @override
  String get trayWorkingText => 'Click this icon to open the window.';

  @override
  String get notifyDone => 'Download finished';

  @override
  String notifyDoneText(int saved) {
    return '$saved videos saved';
  }

  @override
  String notifyFailedText(int saved, int failed) {
    return '$saved videos saved, $failed failed';
  }

  @override
  String get notifyStopped => 'Download stopped';

  @override
  String folderTooltip(String folder) {
    return 'Download folder: $folder';
  }

  @override
  String get folderOther => 'Choose another folder…';

  @override
  String get folderOpen => 'Open the folder';

  @override
  String get qualityBest => 'Best quality';

  @override
  String qualityBestIs(String quality) {
    return 'Best quality ($quality)';
  }

  @override
  String qualityAtMost(String quality) {
    return '$quality at most';
  }
}
