// Keep SDK Material types for this repair; migrate the package separately.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'data/local_store.dart';
import 'features/auth/intro_screen.dart';

class PrintLabs extends StatefulWidget {
  const PrintLabs({super.key});
  @override
  State<PrintLabs> createState() => _PrintLabsState();
}

class _PrintLabsState extends State<PrintLabs> {
  bool dark = false;
  final store = Store();
  @override
  void dispose() {
    store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: store.motionPreference,
    builder: (context, reduceMotion, _) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'PrintLabs',
      theme: buildTheme(false),
      darkTheme: buildTheme(true),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      // A bounded, comfortable reading canvas on desktop; full width on phones.
      builder: (context, child) => LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth > 500
              ? 500.0
              : constraints.maxWidth;
          return ColoredBox(
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xff101010)
                : const Color(0xffE4E4E4),
            child: Center(
              child: SizedBox(
                width: width,
                height: constraints.maxHeight,
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    size: Size(width, constraints.maxHeight),
                    disableAnimations:
                        reduceMotion || MediaQuery.disableAnimationsOf(context),
                  ),
                  child: child!,
                ),
              ),
            ),
          );
        },
      ),
      home: Intro(store: store, toggle: () => setState(() => dark = !dark)),
    ),
  );
}
