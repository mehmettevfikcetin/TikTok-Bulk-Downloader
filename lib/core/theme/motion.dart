import 'package:flutter/widgets.dart';

/// [milliseconds], or nothing for people who switched animations off in the
/// settings of their phone.
Duration motion(BuildContext context, int milliseconds) =>
    MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Duration(milliseconds: milliseconds);
