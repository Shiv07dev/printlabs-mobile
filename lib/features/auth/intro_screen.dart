import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../data/local_store.dart';
import 'auth_screen.dart';
import 'onboarding_art.dart';

enum _StartupPhase { checking, unavailable, onboarding, auth }

/// This gate is the only startup decision point. Authentication is validated
/// before login or onboarding is displayed; the login screen never flashes.
class Intro extends StatefulWidget {
  final Store store;
  final VoidCallback toggle;
  const Intro({super.key, required this.store, required this.toggle});

  @override
  State<Intro> createState() => _IntroState();
}

class _IntroState extends State<Intro> {
  _StartupPhase phase = _StartupPhase.checking;
  bool restored = false;
  int page = 0;
  bool finishing = false;
  bool slowConnection = false;
  Timer? slowTimer;
  int attempt = 0;

  @override
  void initState() {
    super.initState();
    unawaited(start());
  }

  @override
  void dispose() {
    slowTimer?.cancel();
    super.dispose();
  }

  Future<void> start() async {
    final current = ++attempt;
    slowTimer?.cancel();
    if (mounted) {
      setState(() {
        phase = _StartupPhase.checking;
        slowConnection = false;
      });
    }
    slowTimer = Timer(const Duration(seconds: 5), () {
      if (mounted && attempt == current && phase == _StartupPhase.checking) {
        setState(() => slowConnection = true);
      }
    });
    // Let the logo settle while the secure session check runs concurrently.
    final motion = Future<void>.delayed(const Duration(milliseconds: 650));
    SessionRestoreResult result;
    try {
      result = await widget.store.restoreSession();
    } catch (_) {
      result = SessionRestoreResult.unavailable;
    }
    await motion;
    if (!mounted || current != attempt) return;
    slowTimer?.cancel();

    if (result == SessionRestoreResult.authenticated) {
      await widget.store.completeOnboarding();
      if (!mounted || current != attempt) return;
      setState(() {
        restored = true;
        phase = _StartupPhase.auth;
      });
      return;
    }

    if (result == SessionRestoreResult.unavailable) {
      setState(() => phase = _StartupPhase.unavailable);
      return;
    }

    final seen = await widget.store.onboardingComplete();
    if (!mounted || current != attempt) return;
    setState(() {
      restored = false;
      phase = seen ? _StartupPhase.auth : _StartupPhase.onboarding;
    });
  }

  Future<void> finishOnboarding({bool differentAccount = false}) async {
    if (finishing) return;
    setState(() => finishing = true);
    if (differentAccount) await widget.store.clearSavedSession();
    await widget.store.completeOnboarding();
    if (!mounted) return;
    setState(() {
      restored = false;
      phase = _StartupPhase.auth;
      finishing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    switch (phase) {
      case _StartupPhase.auth:
        return Auth(
          store: widget.store,
          toggle: widget.toggle,
          initiallyAuthenticated: restored,
        );
      case _StartupPhase.checking:
        return StartupScreen(slow: slowConnection);
      case _StartupPhase.unavailable:
        return StartupScreen(
          unavailable: true,
          onRetry: finishing ? null : start,
          onSignIn: finishing
              ? null
              : () => finishOnboarding(differentAccount: true),
        );
      case _StartupPhase.onboarding:
        return _Onboarding(
          page: page,
          finishing: finishing,
          onNext: page == 2
              ? () => finishOnboarding()
              : () => setState(() => page++),
          onBack: page == 0 ? null : () => setState(() => page--),
          onSkip: () => finishOnboarding(),
        );
    }
  }
}

class StartupScreen extends StatelessWidget {
  const StartupScreen({
    super.key,
    this.slow = false,
    this.unavailable = false,
    this.onRetry,
    this.onSignIn,
  });
  final bool slow;
  final bool unavailable;
  final VoidCallback? onRetry;
  final VoidCallback? onSignIn;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: brandInk,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (bounds.maxHeight - 48)
                    .clamp(0.0, double.infinity)
                    .toDouble(),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: reduced
                          ? Duration.zero
                          : const Duration(milliseconds: 560),
                      curve: Curves.easeOutCubic,
                      builder: (context, progress, child) => Opacity(
                        opacity: progress,
                        child: Transform.scale(
                          scale: .86 + .14 * progress,
                          child: child,
                        ),
                      ),
                      child: const BrandMark(size: 124, light: true),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'PrintLabs',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 36,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.7,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    unavailable
                        ? 'Could not connect'
                        : slow
                        ? 'The server is waking up…'
                        : 'Connecting securely…',
                    key: ValueKey(
                      unavailable ? 'startup-offline' : 'startup-checking',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xffC0D0D0),
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 28),
                  if (unavailable) ...[
                    const Text(
                      'Your saved session has not been removed. Check your connection and try again.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, height: 1.6),
                    ),
                    gap(20),
                    FilledButton(
                      onPressed: onRetry,
                      style: FilledButton.styleFrom(
                        backgroundColor: brandAccent,
                        foregroundColor: brandInk,
                      ),
                      child: const Text('Retry connection'),
                    ),
                    TextButton(
                      onPressed: onSignIn,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Sign in with another account'),
                    ),
                  ] else
                    Center(
                      child: SizedBox(
                        width: 84,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(5),
                          child: LinearProgressIndicator(
                            minHeight: 3,
                            color: brandAccent,
                            backgroundColor: Colors.white12,
                            value: reduced ? .55 : null,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Onboarding extends StatelessWidget {
  const _Onboarding({
    required this.page,
    required this.finishing,
    required this.onNext,
    required this.onBack,
    required this.onSkip,
  });
  final int page;
  final bool finishing;
  final VoidCallback onNext;
  final VoidCallback? onBack;
  final VoidCallback onSkip;

  static const titles = [
    'Upload your files',
    'Customize your prints',
    'Print. Track. Collect.',
  ];
  static const descriptions = [
    'Choose documents and images from your device, ready for a print-ready preview.',
    'Choose the pages, paper, copies and colour you need. You stay in control of your order.',
    'Choose a print shop, track the progress, and collect your prints when they are ready.',
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(child: brand(size: 34)),
                  TextButton(
                    onPressed: finishing ? null : onSkip,
                    child: const Text('Skip'),
                  ),
                ],
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, bounds) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: bounds.maxHeight),
                      child: AnimatedSwitcher(
                        duration: reduced
                            ? Duration.zero
                            : const Duration(milliseconds: 360),
                        transitionBuilder: (child, animation) => FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween(
                              begin: const Offset(.055, 0),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        ),
                        child: Column(
                          key: ValueKey(page),
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 12),
                            SizedBox(
                              height: (bounds.maxHeight * .56)
                                  .clamp(168.0, 320.0)
                                  .toDouble(),
                              child: OnboardingArt(page: page),
                            ),
                            const SizedBox(height: 25),
                            Text(
                              titles[page],
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                height: 1.14,
                                letterSpacing: -1.3,
                                color: scheme.onSurface,
                              ),
                            ),
                            gap(12),
                            Text(
                              descriptions[page],
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.6,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            gap(14),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  3,
                  (index) => AnimatedContainer(
                    duration: reduced
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    height: 6,
                    width: index == page ? 24 : 7,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: index == page ? brandTeal : scheme.outlineVariant,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  if (onBack != null) ...[
                    IconButton.outlined(
                      onPressed: finishing ? null : onBack,
                      tooltip: 'Previous',
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: FilledButton(
                      onPressed: finishing ? null : onNext,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 54),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(page == 2 ? 'Get started' : 'Continue'),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.arrow_forward_rounded, size: 20),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
