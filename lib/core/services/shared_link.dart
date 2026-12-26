const _rest = r'[^\s<>"]';
final RegExp _link = RegExp(
  'https?://[^\\s<>"/.]+\\.$_rest+',
  caseSensitive: false,
);

/// As people type it, such as `tiktok.com/@user`. It needs a path, since a word
/// after a missing space looks just like a site.
final RegExp _bareLink = RegExp(
  '(?<![\\w@./-])([\\w-]+\\.)+[a-z]{2,}/$_rest+',
  caseSensitive: false,
);
final RegExp _tikTok = RegExp(
  r'^https?://([\w-]+\.)*tiktok\.com([/?#]|$)',
  caseSensitive: false,
);
final RegExp _endOfSentence = RegExp(r'''[.,;:!?)\]}>"'”’»]+$''');

/// The first link in [text], or null. TikTok shares links along with a sentence
/// about the video.
String? findLink(String text) {
  final link = _link.stringMatch(text);
  final found = link ?? _bareLink.stringMatch(text);
  if (found == null) return null;
  return (link == null ? 'https://' : '') +
      found.replaceFirst(_endOfSentence, '');
}

/// Whether [link] leads to TikTok, the one site that the app can log in to.
bool isTikTokLink(String link) => _tikTok.hasMatch(link);

final RegExp _videoSites = RegExp(
  r'^https?://([\w-]+\.)*(tiktok\.com|youtube\.com|youtu\.be|instagram\.com|'
  r'x\.com|twitter\.com|facebook\.com|fb\.watch|pinterest\.\w+|pin\.it|bsky\.app|'
  r'twitch\.tv|streamable\.com|bilibili\.com|soundcloud\.com)/.',
  caseSensitive: false,
);

/// Whether [link] is most likely meant for this app. Any other link may work as
/// well, but people copy links for many reasons.
bool isVideoLink(String link) => _videoSites.hasMatch(link);
