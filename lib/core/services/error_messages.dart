import '../../l10n/app_localizations.dart';
import 'shared_link.dart';

class AppError {
  const AppError(this.message, {this.detail = '', this.loginMayHelp = false});

  /// What happened, in the app language.
  final String message;

  /// The original technical text, empty when there is none to add.
  final String detail;

  final bool loginMayHelp;

  String get full => detail.isEmpty ? message : '$message\n\n$detail';
}

final RegExp _coded = RegExp(r'\[\[([a-z_]+)\]\]\s*(.*)', dotAll: true);
final RegExp _pythonClass = RegExp(r'^[A-Za-z_][A-Za-z0-9_.]*Error:\s*');

/// Translates an error coming from Python. Those look like
/// `[[code]] technical detail`; see app_errors.py for the codes.
///
/// [link] is what the error is about. The app can only log in to TikTok, so for
/// other sites the advice is a different one.
AppError describeError(AppLocalizations l10n, String? raw, {String? link}) {
  final isTikTok = link == null || isTikTokLink(link);
  final text = (raw ?? '').trim();
  final match = _coded.firstMatch(text);
  if (match == null) {
    final message = text.replaceFirst(_pythonClass, '');
    return AppError(message.isEmpty ? l10n.unknownError : message);
  }

  final detail = match.group(2)!.trim();
  final code = match.group(1);
  final message = switch (code) {
    'bad_cookies' => l10n.errorBadCookies,
    'network' => l10n.errorNetwork,
    'login_required' =>
      isTikTok ? l10n.errorLoginRequired : l10n.errorLoginRequiredOther,
    'not_found' => l10n.errorNotFound,
    'region_blocked' => l10n.errorRegionBlocked,
    'rejected' => isTikTok ? l10n.errorRejected : l10n.errorRejectedOther,
    'unsupported' => l10n.errorUnsupported,
    'live' => l10n.errorLive,
    'drm' => l10n.errorDrm,
    'no_videos' =>
      isTikTok ? l10n.noVideosFoundBody : l10n.noVideosFoundBodyOther,
    'extraction_failed' =>
      isTikTok ? l10n.errorExtractionFailed : l10n.errorExtractionFailedOther,
    'save_failed' => l10n.errorSaveFailed,
    'update_failed' => l10n.errorUpdateFailed,
    _ => null,
  };
  if (message == null) {
    return AppError(
        detail.isEmpty ? l10n.unknownError : l10n.errorUnexpected(detail));
  }
  return AppError(
    message,
    detail: detail,
    loginMayHelp: isTikTok &&
        const {'login_required', 'bad_cookies', 'no_videos'}.contains(code),
  );
}
