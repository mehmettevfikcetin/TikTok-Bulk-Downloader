import 'package:flutter/material.dart';

/// The icon that the app has among the others on the phone.
class AppIcon extends StatelessWidget {
  const AppIcon({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/icon/app_icon.png',
        width: size,
        height: size,
        cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
        excludeFromSemantics: true,
      );
}
