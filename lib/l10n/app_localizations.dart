import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('tr'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'TikTok Downloader'**
  String get appTitle;

  /// No description provided for @updateReady.
  ///
  /// In en, this message translates to:
  /// **'Version {version} is ready'**
  String updateReady(String version);

  /// No description provided for @updateReadySub.
  ///
  /// In en, this message translates to:
  /// **'Your login and your list are kept.'**
  String get updateReadySub;

  /// No description provided for @updateReadySubSize.
  ///
  /// In en, this message translates to:
  /// **'{size} MB. Your login and your list are kept.'**
  String updateReadySubSize(int size);

  /// No description provided for @updateAction.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get updateAction;

  /// No description provided for @updateDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading version {version}: {percent}%'**
  String updateDownloading(String version, int percent);

  /// No description provided for @updateInstalling.
  ///
  /// In en, this message translates to:
  /// **'Installing version {version}'**
  String updateInstalling(String version);

  /// No description provided for @updateInstallingSub.
  ///
  /// In en, this message translates to:
  /// **'The app closes and opens again by itself in a moment.'**
  String get updateInstallingSub;

  /// No description provided for @updateFailedDownload.
  ///
  /// In en, this message translates to:
  /// **'The new version could not be downloaded. Check your internet connection; the download goes on where it stopped.'**
  String get updateFailedDownload;

  /// No description provided for @updateFailedSpace.
  ///
  /// In en, this message translates to:
  /// **'There is no room for the new version on the disk. Free some space and try again.'**
  String get updateFailedSpace;

  /// No description provided for @updateFailedInstall.
  ///
  /// In en, this message translates to:
  /// **'The installation could not be opened. You can download the new version from its page and install it; your settings are kept.'**
  String get updateFailedInstall;

  /// No description provided for @updatePage.
  ///
  /// In en, this message translates to:
  /// **'Version page'**
  String get updatePage;

  /// No description provided for @appVersionSub.
  ///
  /// In en, this message translates to:
  /// **'Version {version}. Click to look for a newer one.'**
  String appVersionSub(String version);

  /// No description provided for @appUpToDate.
  ///
  /// In en, this message translates to:
  /// **'You are using the newest version.'**
  String get appUpToDate;

  /// No description provided for @updateCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not look for a new version. Check your internet connection.'**
  String get updateCheckFailed;

  /// No description provided for @later.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get later;

  /// No description provided for @logIn.
  ///
  /// In en, this message translates to:
  /// **'Log in to TikTok'**
  String get logIn;

  /// No description provided for @logInShort.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get logInShort;

  /// No description provided for @logInSub.
  ///
  /// In en, this message translates to:
  /// **'On TikTok\'s own page in a window of its own; your password is not stored'**
  String get logInSub;

  /// No description provided for @loggedIn.
  ///
  /// In en, this message translates to:
  /// **'Logged in.'**
  String get loggedIn;

  /// No description provided for @goOnWithoutLogin.
  ///
  /// In en, this message translates to:
  /// **'Go on without a login'**
  String get goOnWithoutLogin;

  /// No description provided for @loginLater.
  ///
  /// In en, this message translates to:
  /// **'You can log in later from the settings.'**
  String get loginLater;

  /// No description provided for @loginWithFile.
  ///
  /// In en, this message translates to:
  /// **'Other way: import a cookies.txt file'**
  String get loginWithFile;

  /// No description provided for @onboardingStep1Title.
  ///
  /// In en, this message translates to:
  /// **'Install the extension in your browser'**
  String get onboardingStep1Title;

  /// No description provided for @onboardingStep1Body.
  ///
  /// In en, this message translates to:
  /// **'\"Get cookies.txt LOCALLY\" for Chrome and Edge, \"cookies.txt\" for Firefox.'**
  String get onboardingStep1Body;

  /// No description provided for @onboardingStep2Title.
  ///
  /// In en, this message translates to:
  /// **'Export your login'**
  String get onboardingStep2Title;

  /// No description provided for @onboardingStep2Body.
  ///
  /// In en, this message translates to:
  /// **'Log in to tiktok.com in the same browser. On that page, click the icon of the extension and save the file.'**
  String get onboardingStep2Body;

  /// No description provided for @openAddonPage.
  ///
  /// In en, this message translates to:
  /// **'Firefox'**
  String get openAddonPage;

  /// No description provided for @onboardingStep3Title.
  ///
  /// In en, this message translates to:
  /// **'Bring the file here'**
  String get onboardingStep3Title;

  /// No description provided for @onboardingStep3Body.
  ///
  /// In en, this message translates to:
  /// **'The file is as good as your login. Delete it after importing it, and do not share it.'**
  String get onboardingStep3Body;

  /// No description provided for @importing.
  ///
  /// In en, this message translates to:
  /// **'Importing…'**
  String get importing;

  /// No description provided for @importCookieFile.
  ///
  /// In en, this message translates to:
  /// **'Import Cookie File'**
  String get importCookieFile;

  /// No description provided for @couldNotOpenUrl.
  ///
  /// In en, this message translates to:
  /// **'Could not open {url}'**
  String couldNotOpenUrl(String url);

  /// No description provided for @noFileSelected.
  ///
  /// In en, this message translates to:
  /// **'No file selected.'**
  String get noFileSelected;

  /// No description provided for @importFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed: {error}'**
  String importFailed(String error);

  /// No description provided for @cookiesOkNoAge.
  ///
  /// In en, this message translates to:
  /// **'Logged in'**
  String get cookiesOkNoAge;

  /// No description provided for @cookiesOkWithAge.
  ///
  /// In en, this message translates to:
  /// **'Logged in ({days}d)'**
  String cookiesOkWithAge(int days);

  /// No description provided for @cookiesAgingNoAge.
  ///
  /// In en, this message translates to:
  /// **'The login is getting old'**
  String get cookiesAgingNoAge;

  /// No description provided for @cookiesAgingWithAge.
  ///
  /// In en, this message translates to:
  /// **'The login is getting old ({days}d)'**
  String cookiesAgingWithAge(int days);

  /// No description provided for @cookiesExpiredNoAge.
  ///
  /// In en, this message translates to:
  /// **'The login is old — log in again if something fails'**
  String get cookiesExpiredNoAge;

  /// No description provided for @cookiesExpiredWithAge.
  ///
  /// In en, this message translates to:
  /// **'The login is old ({days}d) — log in again if something fails'**
  String cookiesExpiredWithAge(int days);

  /// No description provided for @noCookiesImported.
  ///
  /// In en, this message translates to:
  /// **'Not logged in'**
  String get noCookiesImported;

  /// No description provided for @failedToStartDownloads.
  ///
  /// In en, this message translates to:
  /// **'Failed to start downloads: {error}'**
  String failedToStartDownloads(String error);

  /// No description provided for @cancelFailed.
  ///
  /// In en, this message translates to:
  /// **'Cancel failed: {error}'**
  String cancelFailed(String error);

  /// No description provided for @reimportCookieTitle.
  ///
  /// In en, this message translates to:
  /// **'Import cookies.txt'**
  String get reimportCookieTitle;

  /// No description provided for @reimportCookieSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Takes the login from a browser instead'**
  String get reimportCookieSubtitle;

  /// No description provided for @openSettingsAction.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get openSettingsAction;

  /// No description provided for @cookiesImported.
  ///
  /// In en, this message translates to:
  /// **'Cookies imported.'**
  String get cookiesImported;

  /// No description provided for @reimportFailed.
  ///
  /// In en, this message translates to:
  /// **'Re-import failed: {error}'**
  String reimportFailed(String error);

  /// No description provided for @settingsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTooltip;

  /// No description provided for @singleVideoNotice.
  ///
  /// In en, this message translates to:
  /// **'This link leads to a single post. To download many at once, use the link of a collection or profile.'**
  String get singleVideoNotice;

  /// No description provided for @noVideosFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'No videos found'**
  String get noVideosFoundTitle;

  /// No description provided for @noVideosFoundBody.
  ///
  /// In en, this message translates to:
  /// **'No videos were found behind this link. If the list is private or a collection, you may have to log in to TikTok.'**
  String get noVideosFoundBody;

  /// No description provided for @noVideosYetTitle.
  ///
  /// In en, this message translates to:
  /// **'Start with a video link'**
  String get noVideosYetTitle;

  /// No description provided for @noVideosYetBody.
  ///
  /// In en, this message translates to:
  /// **'Copy a link and come back to this window, or press Ctrl+V. Profiles and collections work too, and so do other sites such as YouTube and Instagram.'**
  String get noVideosYetBody;

  /// No description provided for @urlInputLabel.
  ///
  /// In en, this message translates to:
  /// **'Video link'**
  String get urlInputLabel;

  /// No description provided for @urlInputHint.
  ///
  /// In en, this message translates to:
  /// **'https://www.tiktok.com/@user/collection/…'**
  String get urlInputHint;

  /// No description provided for @fetchLinks.
  ///
  /// In en, this message translates to:
  /// **'Fetch Links'**
  String get fetchLinks;

  /// No description provided for @fetchConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get fetchConnecting;

  /// No description provided for @fetchFound.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} video found…} other{{count} videos found…}}'**
  String fetchFound(int count);

  /// No description provided for @videosFetched.
  ///
  /// In en, this message translates to:
  /// **'{total, plural, one{{total} video fetched} other{{total} videos fetched}}'**
  String videosFetched(int total);

  /// No description provided for @doneOverTotal.
  ///
  /// In en, this message translates to:
  /// **'{completed}/{total}'**
  String doneOverTotal(int completed, int total);

  /// No description provided for @startButton.
  ///
  /// In en, this message translates to:
  /// **'Start ({total})'**
  String startButton(int total);

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @stopping.
  ///
  /// In en, this message translates to:
  /// **'Stopping…'**
  String get stopping;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @retryAllFailed.
  ///
  /// In en, this message translates to:
  /// **'Retry failed ({count})'**
  String retryAllFailed(int count);

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAll;

  /// No description provided for @selectedOfTotal.
  ///
  /// In en, this message translates to:
  /// **'{selected}/{total} selected'**
  String selectedOfTotal(int selected, int total);

  /// No description provided for @errorCopiedToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Error copied to clipboard'**
  String get errorCopiedToClipboard;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @resume.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get resume;

  /// No description provided for @queueStopped.
  ///
  /// In en, this message translates to:
  /// **'Downloading stopped; the remaining videos were not tried. {reason}'**
  String queueStopped(String reason);

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @viewFullError.
  ///
  /// In en, this message translates to:
  /// **'View full error'**
  String get viewFullError;

  /// No description provided for @errorScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get errorScreenTitle;

  /// No description provided for @unknownError.
  ///
  /// In en, this message translates to:
  /// **'Unknown error'**
  String get unknownError;

  /// No description provided for @errorBadCookies.
  ///
  /// In en, this message translates to:
  /// **'The login could not be read. Log in again.'**
  String get errorBadCookies;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Could not connect to the internet. Check your connection and try again.'**
  String get errorNetwork;

  /// No description provided for @errorLoginRequired.
  ///
  /// In en, this message translates to:
  /// **'This content is private or needs a login. Log in with an account that has access.'**
  String get errorLoginRequired;

  /// No description provided for @errorNotFound.
  ///
  /// In en, this message translates to:
  /// **'Content not found. It may have been deleted, or the link is wrong.'**
  String get errorNotFound;

  /// No description provided for @errorRegionBlocked.
  ///
  /// In en, this message translates to:
  /// **'The site does not provide this content. It may be deleted, or blocked for your region or network.'**
  String get errorRegionBlocked;

  /// No description provided for @errorRejected.
  ///
  /// In en, this message translates to:
  /// **'TikTok refused the request. Wait a little and try again; if it keeps happening, log in again.'**
  String get errorRejected;

  /// No description provided for @errorUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This link is not supported. Try the link of the video\'s own page.'**
  String get errorUnsupported;

  /// No description provided for @errorExtractionFailed.
  ///
  /// In en, this message translates to:
  /// **'The TikTok page could not be read. Log in again, or try again later; the engine updates itself.'**
  String get errorExtractionFailed;

  /// No description provided for @errorSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'The video was downloaded but could not be saved to the folder. Check that there is space on the disk and that the folder is still there.'**
  String get errorSaveFailed;

  /// No description provided for @errorUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'The engine could not be updated. Check your internet connection and try again.'**
  String get errorUpdateFailed;

  /// No description provided for @errorUnexpected.
  ///
  /// In en, this message translates to:
  /// **'Unexpected error: {detail}'**
  String errorUnexpected(String detail);

  /// No description provided for @sectionCookies.
  ///
  /// In en, this message translates to:
  /// **'TikTok login'**
  String get sectionCookies;

  /// No description provided for @sectionDownloadLocation.
  ///
  /// In en, this message translates to:
  /// **'Download location'**
  String get sectionDownloadLocation;

  /// No description provided for @sectionAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get sectionAbout;

  /// No description provided for @sectionAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get sectionAppearance;

  /// No description provided for @reimportCookiesItem.
  ///
  /// In en, this message translates to:
  /// **'Import cookies.txt'**
  String get reimportCookiesItem;

  /// No description provided for @reimportCookiesItemSub.
  ///
  /// In en, this message translates to:
  /// **'Takes the login from a browser instead'**
  String get reimportCookiesItemSub;

  /// No description provided for @clearCookies.
  ///
  /// In en, this message translates to:
  /// **'Delete login'**
  String get clearCookies;

  /// No description provided for @downloadLocationBody.
  ///
  /// In en, this message translates to:
  /// **'Click to open the folder'**
  String get downloadLocationBody;

  /// No description provided for @aboutAppName.
  ///
  /// In en, this message translates to:
  /// **'TikTok Downloader'**
  String get aboutAppName;

  /// No description provided for @engine.
  ///
  /// In en, this message translates to:
  /// **'Engine'**
  String get engine;

  /// No description provided for @engineSub.
  ///
  /// In en, this message translates to:
  /// **'yt-dlp {version}. Updates itself; click to look now.'**
  String engineSub(String version);

  /// No description provided for @engineUpToDate.
  ///
  /// In en, this message translates to:
  /// **'The engine is already up to date.'**
  String get engineUpToDate;

  /// No description provided for @clearCookiesDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete the login?'**
  String get clearCookiesDialogTitle;

  /// No description provided for @clearCookiesDialogBody.
  ///
  /// In en, this message translates to:
  /// **'The login is deleted from this app and you return to the start screen. Public content can still be downloaded. Your downloaded files are not affected.'**
  String get clearCookiesDialogBody;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get clear;

  /// No description provided for @clearCookiesFailed.
  ///
  /// In en, this message translates to:
  /// **'The login could not be deleted: {error}'**
  String clearCookiesFailed(String error);

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageTurkish.
  ///
  /// In en, this message translates to:
  /// **'Türkçe'**
  String get languageTurkish;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @statusSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get statusSaved;

  /// No description provided for @statusSkipped.
  ///
  /// In en, this message translates to:
  /// **'Already saved'**
  String get statusSkipped;

  /// No description provided for @statusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get statusFailed;

  /// No description provided for @statusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get statusCancelled;

  /// No description provided for @statusDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get statusDownloading;

  /// No description provided for @statusWaitingNetwork.
  ///
  /// In en, this message translates to:
  /// **'Waiting for internet'**
  String get statusWaitingNetwork;

  /// No description provided for @statusPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get statusPaused;

  /// No description provided for @statusQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get statusQueued;

  /// No description provided for @statusDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get statusDone;

  /// No description provided for @paste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get paste;

  /// No description provided for @clipboardHasNoLink.
  ///
  /// In en, this message translates to:
  /// **'There is no link on the clipboard.'**
  String get clipboardHasNoLink;

  /// No description provided for @videosSaved.
  ///
  /// In en, this message translates to:
  /// **'videos saved'**
  String get videosSaved;

  /// No description provided for @countSkipped.
  ///
  /// In en, this message translates to:
  /// **'{count} already saved'**
  String countSkipped(int count);

  /// No description provided for @countFailed.
  ///
  /// In en, this message translates to:
  /// **'{count} failed'**
  String countFailed(int count);

  /// No description provided for @openDownloads.
  ///
  /// In en, this message translates to:
  /// **'Open downloads'**
  String get openDownloads;

  /// No description provided for @openDownloadsYourself.
  ///
  /// In en, this message translates to:
  /// **'The folder could not be opened: {folder}'**
  String openDownloadsYourself(String folder);

  /// No description provided for @fileNotFound.
  ///
  /// In en, this message translates to:
  /// **'The file was not found. It may have been deleted or moved to another folder.'**
  String get fileNotFound;

  /// No description provided for @notDownloadedTitle.
  ///
  /// In en, this message translates to:
  /// **'Not downloaded'**
  String get notDownloadedTitle;

  /// No description provided for @howItWorks.
  ///
  /// In en, this message translates to:
  /// **'How does it work?'**
  String get howItWorks;

  /// No description provided for @howItWorksSub.
  ///
  /// In en, this message translates to:
  /// **'Opens the short exercise again'**
  String get howItWorksSub;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get next;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @tourShareTitle.
  ///
  /// In en, this message translates to:
  /// **'Copy the link'**
  String get tourShareTitle;

  /// No description provided for @tourShareBody.
  ///
  /// In en, this message translates to:
  /// **'On a video you like, click Share and then Copy link. You can try it here.'**
  String get tourShareBody;

  /// No description provided for @tourShareDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'No need to paste'**
  String get tourShareDoneTitle;

  /// No description provided for @tourShareDoneBody.
  ///
  /// In en, this message translates to:
  /// **'When you come back to this window, the app knows the link you copied. The link of a profile or collection brings all of its videos. Other sites work too.'**
  String get tourShareDoneBody;

  /// No description provided for @tourShareButton.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get tourShareButton;

  /// No description provided for @tourPickTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose what you want'**
  String get tourPickTitle;

  /// No description provided for @tourPickBody.
  ///
  /// In en, this message translates to:
  /// **'Click covers to choose them or leave them out, then click Start.'**
  String get tourPickBody;

  /// No description provided for @tourRunTitle.
  ///
  /// In en, this message translates to:
  /// **'The covers get their colour'**
  String get tourRunTitle;

  /// No description provided for @tourRunBody.
  ///
  /// In en, this message translates to:
  /// **'As the colour rises, the video comes in. In a real download you can close the window; it goes on from the icon next to the clock.'**
  String get tourRunBody;

  /// No description provided for @tourDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'That is all'**
  String get tourDoneTitle;

  /// No description provided for @tourDoneBody.
  ///
  /// In en, this message translates to:
  /// **'The files are saved in the folder TikTok Downloader of your downloads; you can change it in the settings. Click a saved cover to open its video.'**
  String get tourDoneBody;

  /// No description provided for @loginTitle.
  ///
  /// In en, this message translates to:
  /// **'Do you need to log in?'**
  String get loginTitle;

  /// No description provided for @loginNotNeeded.
  ///
  /// In en, this message translates to:
  /// **'Without a login'**
  String get loginNotNeeded;

  /// No description provided for @loginNotNeededBody.
  ///
  /// In en, this message translates to:
  /// **'Public videos, photo posts and profiles'**
  String get loginNotNeededBody;

  /// No description provided for @loginNeeded.
  ///
  /// In en, this message translates to:
  /// **'With a login'**
  String get loginNeeded;

  /// No description provided for @loginNeededBody.
  ///
  /// In en, this message translates to:
  /// **'Collections as well, and everything that only your account can see'**
  String get loginNeededBody;

  /// No description provided for @sectionFeel.
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get sectionFeel;

  /// No description provided for @sounds.
  ///
  /// In en, this message translates to:
  /// **'Sounds'**
  String get sounds;

  /// No description provided for @soundsSub.
  ///
  /// In en, this message translates to:
  /// **'When choosing, starting and finishing'**
  String get soundsSub;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'Like Windows'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @licenses.
  ///
  /// In en, this message translates to:
  /// **'Open source licences'**
  String get licenses;

  /// No description provided for @noVideosFoundBodyOther.
  ///
  /// In en, this message translates to:
  /// **'No videos were found behind this link.'**
  String get noVideosFoundBodyOther;

  /// No description provided for @pasteLinkFirst.
  ///
  /// In en, this message translates to:
  /// **'Paste a video link first.'**
  String get pasteLinkFirst;

  /// No description provided for @notALink.
  ///
  /// In en, this message translates to:
  /// **'There is no link in this text.'**
  String get notALink;

  /// No description provided for @fetchUpdating.
  ///
  /// In en, this message translates to:
  /// **'Updating the engine, then trying again…'**
  String get fetchUpdating;

  /// No description provided for @clearList.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clearList;

  /// No description provided for @clearListFailed.
  ///
  /// In en, this message translates to:
  /// **'The list could not be cleared: {error}'**
  String clearListFailed(String error);

  /// No description provided for @errorExtractionFailedOther.
  ///
  /// In en, this message translates to:
  /// **'The site could not be read. Try again later; the engine updates itself.'**
  String get errorExtractionFailedOther;

  /// No description provided for @errorRejectedOther.
  ///
  /// In en, this message translates to:
  /// **'The site refused the request. Wait a little and try again. Some sites do not let apps download.'**
  String get errorRejectedOther;

  /// No description provided for @errorLoginRequiredOther.
  ///
  /// In en, this message translates to:
  /// **'This content is private, or the site asks for a login. In this app you can only log in to TikTok.'**
  String get errorLoginRequiredOther;

  /// No description provided for @errorLive.
  ///
  /// In en, this message translates to:
  /// **'Live streams cannot be downloaded. Try the recording once it is over.'**
  String get errorLive;

  /// No description provided for @errorDrm.
  ///
  /// In en, this message translates to:
  /// **'This site protects its videos against copying, so they cannot be downloaded.'**
  String get errorDrm;

  /// No description provided for @loginWindowOpen.
  ///
  /// In en, this message translates to:
  /// **'Log in to TikTok in the window that opens. It closes by itself when you are done.'**
  String get loginWindowOpen;

  /// No description provided for @loginFailed.
  ///
  /// In en, this message translates to:
  /// **'The login window could not be opened. It needs Microsoft Edge or Google Chrome.'**
  String get loginFailed;

  /// No description provided for @openChromeStore.
  ///
  /// In en, this message translates to:
  /// **'Chrome and Edge'**
  String get openChromeStore;

  /// No description provided for @clipboardLink.
  ///
  /// In en, this message translates to:
  /// **'There is a link on the clipboard'**
  String get clipboardLink;

  /// No description provided for @clipboardFetch.
  ///
  /// In en, this message translates to:
  /// **'Fetch'**
  String get clipboardFetch;

  /// No description provided for @changeFolder.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get changeFolder;

  /// No description provided for @folderChanged.
  ///
  /// In en, this message translates to:
  /// **'Videos are now saved to {folder}'**
  String folderChanged(String folder);

  /// No description provided for @folderBusy.
  ///
  /// In en, this message translates to:
  /// **'The folder cannot be changed while downloads are running.'**
  String get folderBusy;

  /// No description provided for @folderFailed.
  ///
  /// In en, this message translates to:
  /// **'The folder cannot be used: {error}'**
  String folderFailed(String error);

  /// No description provided for @oldFolderFound.
  ///
  /// In en, this message translates to:
  /// **'Going on with the folder of the old program: {folder}. The {count} videos in it will not be downloaded again.'**
  String oldFolderFound(String folder, int count);

  /// No description provided for @engineUpdated.
  ///
  /// In en, this message translates to:
  /// **'Engine updated: yt-dlp {version}'**
  String engineUpdated(String version);

  /// No description provided for @tourCopyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get tourCopyLink;

  /// No description provided for @trayOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get trayOpen;

  /// No description provided for @trayQuit.
  ///
  /// In en, this message translates to:
  /// **'Quit'**
  String get trayQuit;

  /// No description provided for @trayWorkingTitle.
  ///
  /// In en, this message translates to:
  /// **'The download goes on'**
  String get trayWorkingTitle;

  /// No description provided for @trayWorkingText.
  ///
  /// In en, this message translates to:
  /// **'Click this icon to open the window.'**
  String get trayWorkingText;

  /// No description provided for @notifyDone.
  ///
  /// In en, this message translates to:
  /// **'Download finished'**
  String get notifyDone;

  /// No description provided for @notifyDoneText.
  ///
  /// In en, this message translates to:
  /// **'{saved} videos saved'**
  String notifyDoneText(int saved);

  /// No description provided for @notifyFailedText.
  ///
  /// In en, this message translates to:
  /// **'{saved} videos saved, {failed} failed'**
  String notifyFailedText(int saved, int failed);

  /// No description provided for @notifyStopped.
  ///
  /// In en, this message translates to:
  /// **'Download stopped'**
  String get notifyStopped;

  /// No description provided for @folderTooltip.
  ///
  /// In en, this message translates to:
  /// **'Download folder: {folder}'**
  String folderTooltip(String folder);

  /// No description provided for @folderOther.
  ///
  /// In en, this message translates to:
  /// **'Choose another folder…'**
  String get folderOther;

  /// No description provided for @folderOpen.
  ///
  /// In en, this message translates to:
  /// **'Open the folder'**
  String get folderOpen;

  /// No description provided for @qualityBest.
  ///
  /// In en, this message translates to:
  /// **'Best quality'**
  String get qualityBest;

  /// No description provided for @qualityBestIs.
  ///
  /// In en, this message translates to:
  /// **'Best quality ({quality})'**
  String qualityBestIs(String quality);

  /// No description provided for @qualityAtMost.
  ///
  /// In en, this message translates to:
  /// **'{quality} at most'**
  String qualityAtMost(String quality);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
