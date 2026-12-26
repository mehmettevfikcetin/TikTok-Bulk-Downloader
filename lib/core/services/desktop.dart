import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What the app does around its window; see windows/runner/desktop.cpp.
const _channel = MethodChannel('tiktok_indirici/desktop');

/// Shows on the taskbar that [percent] of the work is done. While there is work,
/// closing the window only hides it, and the PC stays awake. Null for none.
Future<void> showWork(int? percent) => _tell('setWork', {'percent': percent ?? -1});

/// Makes the title of the window dark or light.
Future<void> showTitleBar({required bool dark}) => _tell('setDark', {'dark': dark});

/// Tells the user something while the window is not in front.
Future<void> notify(String title, String text) =>
    _tell('notify', {'title': title, 'text': text});

Future<void> playSoundFile(String path) => _tell('playSound', {'path': path});

/// Closes the app, whatever it is doing.
Future<void> quitApp() => _tell('quit', const {});

/// The texts of the icon next to the clock.
Future<void> setDesktopTexts({
  required String open,
  required String quit,
  required String workingTitle,
  required String workingText,
}) =>
    _tell('setTexts', {
      'open': open,
      'quit': quit,
      'workingTitle': workingTitle,
      'workingText': workingText,
    });

/// These are extras: nothing may fail because one of them does.
Future<void> _tell(String method, Map<String, Object> args) async {
  try {
    await _channel.invokeMethod<void>(method, args);
  } on Exception catch (e) {
    debugPrint('$method failed: $e');
  }
}
