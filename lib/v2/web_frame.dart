import 'package:flutter/material.dart';

import 'kit/kit.dart';

/// Keeps the phone layouts at phone width on tablets and computers, centred on
/// a plain background, instead of stretching them across the window.
class WebFrame extends StatelessWidget {
  const WebFrame({super.key, required this.child});
  final Widget child;

  static const maxWidth = 480.0;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    if (mq.size.width <= maxWidth) return child;
    return ColoredBox(
      color: ZC.of(context).surface3,
      child: Center(
        child: SizedBox(
          width: maxWidth,
          child: ClipRect(
            child: MediaQuery(
              data: mq.copyWith(size: Size(maxWidth, mq.size.height)),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
