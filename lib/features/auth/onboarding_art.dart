import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Illustrative UI objects rather than screenshots: each page has one specific,
/// animated visual explanation of the corresponding PrintLabs workflow.
class OnboardingArt extends StatelessWidget {
  const OnboardingArt({super.key, required this.page});
  final int page;

  static const light = Color(0xffEDF7F4);
  static const muted = Color(0xffA3B6B9);
  static const line = Color(0xffD7E1E1);

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xff111B24), Color(0xff192D36)],
          ),
        ),
        child: Semantics(
          image: true,
          label: [
            'PDF and document files being uploaded',
            'Paper, copies and colour print choices',
            'A printed order ready for collection',
          ][page],
          child: ExcludeSemantics(
            child: Center(
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: 320,
                  height: 270,
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(page),
                    duration: reduced
                        ? Duration.zero
                        : const Duration(milliseconds: 560),
                    curve: Curves.easeOutCubic,
                    tween: Tween(begin: 0, end: 1),
                    builder: (context, progress, child) => Stack(
                      alignment: Alignment.center,
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          left: 40,
                          top: 27,
                          child: Container(
                            width: 240,
                            height: 218,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: brandAccent.withValues(alpha: .055),
                              border: Border.all(color: Colors.white12),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 57,
                          top: 48,
                          child: Container(
                            width: 206,
                            height: 176,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: brandAccent.withValues(alpha: .16),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 30,
                          top: 38,
                          child: _dot(6, brandAccent),
                        ),
                        Positioned(
                          right: 28,
                          bottom: 48,
                          child: _dot(8, Colors.white38),
                        ),
                        Opacity(
                          opacity: progress,
                          child: Transform.translate(
                            offset: Offset(0, (1 - progress) * 20),
                            child: Transform.scale(
                              scale: .90 + .10 * progress,
                              child: child,
                            ),
                          ),
                        ),
                      ],
                    ),
                    child: MediaQuery.withNoTextScaling(
                      child: switch (page) {
                        0 => _upload(),
                        1 => _customize(),
                        _ => _collect(),
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static Widget _dot(double diameter, Color color) => Container(
    width: diameter,
    height: diameter,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );

  static BoxDecoration _sheet({
    Color color = Colors.white,
    double radius = 16,
  }) => BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    boxShadow: const [
      BoxShadow(color: Color(0x30000000), blurRadius: 18, offset: Offset(0, 9)),
    ],
  );

  static Widget _line(double width, {Color color = line, double height = 6}) =>
      Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(4),
        ),
      );

  static Widget _fileCard(String type, IconData icon, Color tone) => Container(
    width: 94,
    height: 116,
    padding: const EdgeInsets.all(12),
    decoration: _sheet(color: light),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            color: tone.withValues(alpha: .13),
          ),
          child: Icon(icon, color: tone, size: 20),
        ),
        const Spacer(),
        Text(
          type,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13,
            color: brandInk,
          ),
        ),
        const SizedBox(height: 5),
        _line(48),
      ],
    ),
  );

  static Widget _upload() => SizedBox(
    width: 284,
    height: 238,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 10,
          top: 53,
          child: Transform.rotate(
            angle: -.13,
            child: _fileCard(
              'DOCX',
              Icons.description_outlined,
              const Color(0xff3168A6),
            ),
          ),
        ),
        Positioned(
          right: 10,
          top: 53,
          child: Transform.rotate(
            angle: .13,
            child: _fileCard('JPG', Icons.image_outlined, brandTeal),
          ),
        ),
        Positioned(
          left: 87,
          top: 23,
          child: Container(
            width: 114,
            height: 155,
            padding: const EdgeInsets.all(15),
            decoration: _sheet(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.picture_as_pdf_outlined,
                  color: Color(0xffB04940),
                  size: 35,
                ),
                const Spacer(),
                const Text(
                  'PDF',
                  style: TextStyle(
                    color: brandInk,
                    fontWeight: FontWeight.w800,
                    fontSize: 19,
                  ),
                ),
                const SizedBox(height: 8),
                _line(67),
                const SizedBox(height: 6),
                _line(42),
              ],
            ),
          ),
        ),
        Positioned(
          left: 100,
          bottom: 14,
          child: Container(
            width: 84,
            height: 66,
            decoration: BoxDecoration(
              color: brandAccent,
              borderRadius: BorderRadius.circular(19),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 12,
                  offset: Offset(0, 7),
                ),
              ],
            ),
            child: const Icon(
              Icons.cloud_upload_outlined,
              color: brandInk,
              size: 38,
            ),
          ),
        ),
      ],
    ),
  );

  static Widget _customize() => SizedBox(
    width: 286,
    height: 240,
    child: Stack(
      children: [
        Positioned(
          left: 24,
          top: 19,
          child: Transform.rotate(
            angle: -.08,
            child: Container(
              width: 120,
              height: 172,
              padding: const EdgeInsets.all(14),
              decoration: _sheet(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _line(70, color: brandInk, height: 8),
                  const SizedBox(height: 9),
                  _line(83),
                  const SizedBox(height: 5),
                  _line(68),
                  const SizedBox(height: 12),
                  Container(
                    width: 90,
                    height: 49,
                    decoration: BoxDecoration(
                      color: light,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final h in [16.0, 29.0, 21.0, 36.0])
                          Container(width: 11, height: h, color: brandTeal),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  _line(83),
                  const SizedBox(height: 5),
                  _line(56),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          right: 13,
          top: 63,
          child: Container(
            width: 156,
            height: 154,
            padding: const EdgeInsets.all(13),
            decoration: _sheet(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.tune_rounded, color: brandTeal, size: 19),
                    SizedBox(width: 5),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Print settings',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: brandInk,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                _option('Paper', 'A4'),
                const SizedBox(height: 9),
                _option('Copies', '1'),
                const SizedBox(height: 9),
                Row(
                  children: [
                    const Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Colour',
                          style: TextStyle(fontSize: 12, color: brandInk),
                        ),
                      ),
                    ),
                    _dot(14, const Color(0xff263842)),
                    const SizedBox(width: 5),
                    _dot(14, brandAccent),
                    const SizedBox(width: 5),
                    _dot(14, const Color(0xffE4B56F)),
                  ],
                ),
              ],
            ),
          ),
        ),
        Positioned(
          left: 23,
          bottom: 9,
          child: Container(
            width: 76,
            height: 46,
            decoration: BoxDecoration(
              color: brandAccent,
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(Icons.check_rounded, color: brandInk, size: 29),
          ),
        ),
      ],
    ),
  );

  static Widget _option(String title, String value) => Row(
    children: [
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            title,
            style: const TextStyle(color: brandInk, fontSize: 12),
          ),
        ),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
        decoration: BoxDecoration(
          color: light,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          value,
          style: const TextStyle(
            color: brandTeal,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    ],
  );

  static Widget _collect() => SizedBox(
    width: 286,
    height: 240,
    child: Stack(
      children: [
        Positioned(
          left: 33,
          top: 23,
          child: Transform.rotate(
            angle: -.06,
            child: Container(
              width: 170,
              height: 149,
              padding: const EdgeInsets.all(16),
              decoration: _sheet(color: light),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.storefront_outlined,
                    color: brandInk,
                    size: 44,
                  ),
                  const Spacer(),
                  _line(104, color: brandTeal, height: 8),
                  const SizedBox(height: 7),
                  _line(85),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          right: 10,
          top: 79,
          child: Container(
            width: 179,
            height: 120,
            padding: const EdgeInsets.all(15),
            decoration: _sheet(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: light,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_circle_outline_rounded,
                        color: brandTeal,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 9),
                    const Expanded(
                      child: Text(
                        'Ready to collect',
                        style: TextStyle(
                          color: brandInk,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                _line(142, color: brandAccent, height: 7),
                const SizedBox(height: 9),
                const FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Order status updated',
                    style: TextStyle(color: Color(0xff65767C), fontSize: 10),
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          left: 35,
          bottom: 9,
          child: Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: brandAccent,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.location_on_outlined,
              color: brandInk,
              size: 29,
            ),
          ),
        ),
      ],
    ),
  );
}
