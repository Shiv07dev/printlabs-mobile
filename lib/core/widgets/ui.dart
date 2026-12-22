// Keep SDK Material types for this repair; migrate the package separately.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

Widget heading(String s) => Text(
  s,
  style: const TextStyle(
    fontSize: 25,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.1,
  ),
);
Widget panel(Widget child) => Card(
  child: Builder(
    builder: (context) => Padding(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 360 ? 12 : 14),
      child: child,
    ),
  ),
);

/// A restrained brand surface shared by customer and business dashboards.
BoxDecoration brandSurface({bool deep = false}) => BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: deep
        ? const [Color(0xff0D1620), Color(0xff183A3B)]
        : const [Color(0xff0D1620), Color(0xff243F45)],
  ),
  borderRadius: BorderRadius.circular(24),
  border: Border.all(color: Colors.white.withValues(alpha: .10)),
);

/// Finite, accessible motion; values reflect actual order data, never timers.
class StatusProgress extends StatelessWidget {
  const StatusProgress({super.key, required this.value, this.color = violet});
  final double value;
  final Color color;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween<double>(begin: 0, end: value.clamp(0.0, 1.0).toDouble()),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 400),
    curve: Curves.easeOutCubic,
    builder: (context, progress, _) => ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: LinearProgressIndicator(
        value: progress,
        minHeight: 6,
        color: color == violet ? Theme.of(context).colorScheme.primary : color,
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      ),
    ),
  );
}

Widget emptyPanel(
  IconData icon,
  String title,
  String message, {
  String? action,
  VoidCallback? onAction,
}) => panel(
  Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      tileIcon(icon),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            bold(title),
            gap(4),
            sub(message),
            if (action != null && onAction != null)
              TextButton(onPressed: onAction, child: Text(action)),
          ],
        ),
      ),
    ],
  ),
);
Widget gap([double h = 16]) => SizedBox(height: h);
Widget eyebrow(String s) => Builder(
  builder: (context) => Text(
    s,
    style: TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.3,
      color: Theme.of(context).colorScheme.primary,
    ),
  ),
);
Widget referenceTitle(String s) => Text(
  s,
  style: const TextStyle(
    fontSize: 31,
    fontWeight: FontWeight.w700,
    letterSpacing: -1.3,
    height: 1.15,
  ),
);
Widget reveal(Widget child, {int delay = 0}) => Builder(
  builder: (context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 360 + delay),
      curve: Curves.easeOutCubic,
      builder: (_, value, content) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - value)),
          child: content,
        ),
      ),
      child: child,
    );
  },
);
Route<T> slide<T>(Widget child) => PageRouteBuilder<T>(
  pageBuilder: (_, a, b) => child,
  transitionDuration: const Duration(milliseconds: 350),
  transitionsBuilder: (context, a, b, ch) =>
      MediaQuery.disableAnimationsOf(context)
      ? ch
      : FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(.06, 0),
              end: Offset.zero,
            ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
            child: ch,
          ),
        ),
);
Widget tileIcon(IconData i, {Color color = violet}) => Builder(
  builder: (context) {
    final tone = color == violet
        ? Theme.of(context).colorScheme.primary
        : color;
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: tone.withValues(alpha: .13),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Icon(i, color: tone),
    );
  },
);
void notice(BuildContext c, String s) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(s)));
Widget sub(String text) => Builder(
  builder: (context) => Text(
    text,
    style: TextStyle(
      fontSize: 13,
      height: 1.35,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  ),
);
Widget bold(String text, {double size = 16}) => Text(
  text,
  style: TextStyle(
    fontSize: size,
    fontWeight: FontWeight.w800,
    letterSpacing: -.3,
  ),
);
Widget full(String text, VoidCallback? cb, {bool accent = false}) => SizedBox(
  width: double.infinity,
  child: FilledButton(
    // Reference primary actions are always monochrome.
    style: null,
    onPressed: cb,
    child: Text(text, textAlign: TextAlign.center),
  ),
);
Widget badge(String text, {Color color = violet}) => Builder(
  builder: (context) {
    final tone = color == violet
        ? Theme.of(context).colorScheme.primary
        : color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: .13),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: tone,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  },
);
Widget section(String text, [VoidCallback? action]) => Row(
  children: [
    Expanded(child: bold(text, size: 18)),
    if (action != null)
      TextButton(onPressed: action, child: const Text('See all ›')),
  ],
);

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 28, this.light = false});
  final double size;
  final bool light;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size * .22),
    child: Image.asset(
      light || Theme.of(context).brightness == Brightness.dark
          ? 'assets/printlabs_mark_inverse.png'
          : 'assets/printlabs_mark.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      semanticLabel: 'PrintLabs',
    ),
  );
}

Widget brand({bool light = false, double size = 48}) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    BrandMark(size: size, light: light),
    const SizedBox(width: 10),
    Flexible(
      child: Text(
        'PrintLabs',
        style: TextStyle(
          fontSize: size * .57,
          fontWeight: FontWeight.w700,
          letterSpacing: -1.2,
          color: light ? Colors.white : null,
        ),
      ),
    ),
  ],
);

/// Header taken from the supplied reference, with a working back control on subpages.
class ReferenceHeader extends StatelessWidget implements PreferredSizeWidget {
  const ReferenceHeader({
    super.key,
    required this.onProfile,
    this.onBack,
    this.muted = false,
  });
  final VoidCallback onProfile;
  final VoidCallback? onBack;
  final bool muted;
  @override
  Size get preferredSize => const Size.fromHeight(72);
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AppBar(
      toolbarHeight: 72,
      automaticallyImplyLeading: false,
      backgroundColor: Theme.of(context).colorScheme.surface,
      titleSpacing: 22,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onBack != null)
            IconButton(
              tooltip: 'Back',
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back_rounded),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 44),
            ),
          if (onBack == null)
            Flexible(child: brand(size: 38))
          else
            const BrandMark(size: 38),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: IconButton(
            tooltip: 'Account menu',
            onPressed: onProfile,
            icon: CircleAvatar(
              radius: 17,
              backgroundColor: dark ? brandAccent : brandInk,
              foregroundColor: dark ? Colors.black : Colors.white,
              child: const Icon(Icons.person, size: 19),
            ),
          ),
        ),
      ],
    );
  }
}

IconData fileIcon(String name) {
  final ext = name.split('.').last.toLowerCase();
  return switch (ext) {
    'doc' || 'docx' || 'odt' || 'rtf' => Icons.description,
    'xls' || 'xlsx' || 'ods' || 'csv' || 'tsv' => Icons.table_chart_outlined,
    'jpg' ||
    'jpeg' ||
    'png' ||
    'bmp' ||
    'gif' ||
    'tiff' ||
    'tif' ||
    'webp' => Icons.image,
    'ppt' || 'pptx' || 'odp' => Icons.slideshow,
    _ => Icons.picture_as_pdf_outlined,
  };
}

List<Color> fileColors(String name) {
  final ext = name.split('.').last.toLowerCase();
  return switch (ext) {
    'doc' ||
    'docx' ||
    'odt' ||
    'rtf' => const [Color(0xff3B37D5), Color(0xff17136C)],
    'xls' ||
    'xlsx' ||
    'ods' ||
    'csv' ||
    'tsv' => const [Color(0xff287F50), Color(0xff12462A)],
    'jpg' ||
    'jpeg' ||
    'png' ||
    'bmp' ||
    'gif' ||
    'tiff' ||
    'tif' ||
    'webp' => const [Color(0xff32C7A4), Color(0xff175B4B)],
    'ppt' || 'pptx' || 'odp' => const [Color(0xffD67E2A), Color(0xff974119)],
    _ => const [Color(0xff990E13), Color(0xff380505)],
  };
}

class ReferenceFileTile extends StatelessWidget {
  const ReferenceFileTile({
    super.key,
    required this.name,
    required this.meta,
    required this.onTap,
  });
  final String name, meta;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    borderRadius: BorderRadius.circular(7),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(7),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: fileColors(name),
          ),
        ),
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(fileIcon(name), color: Colors.white, size: 24),
            const Spacer(),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              meta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xffE7E7E7), fontSize: 10),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Receipt-like surface with round punch notches and a scalloped bottom edge.
class ReceiptPaper extends StatelessWidget {
  const ReceiptPaper({super.key, required this.child, this.ticket = true});
  final Widget child;
  final bool ticket;
  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: _ReceiptClipper(ticket),
    child: ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 22, 18, 24),
        child: child,
      ),
    ),
  );
}

class _ReceiptClipper extends CustomClipper<Path> {
  const _ReceiptClipper(this.ticket);
  final bool ticket;
  @override
  Path getClip(Size size) {
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(26)),
      );
    if (!ticket) return outline;
    final cut = Path();
    for (final x in [0.0, size.width]) {
      cut.addOval(
        Rect.fromCircle(center: Offset(x, size.height * .32), radius: 10),
      );
    }
    for (double x = 10; x < size.width; x += 20) {
      cut.addOval(Rect.fromCircle(center: Offset(x, size.height), radius: 10));
    }
    return Path.combine(PathOperation.difference, outline, cut);
  }

  @override
  bool shouldReclip(covariant _ReceiptClipper oldClipper) =>
      oldClipper.ticket != ticket;
}

Widget receiptLine(String label, String value, {bool strong = false}) =>
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: strong ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12,
                fontWeight: strong ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
void go(BuildContext c, Widget w) => Navigator.of(c).push(slide(w));

Future<String?> rejectionReason(BuildContext context) async {
  var reason = '';
  return showDialog<String>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: const Text('Reject order'),
      content: TextField(
        maxLength: 300,
        maxLines: 3,
        onChanged: (value) => reason = value.trim(),
        decoration: const InputDecoration(labelText: 'Reason for the customer'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (reason.isEmpty) {
              notice(dialog, 'Enter a reason.');
              return;
            }
            Navigator.pop(dialog, reason);
          },
          child: const Text('Reject'),
        ),
      ],
    ),
  );
}

Widget profileIdentity(
  BuildContext context, {
  required String name,
  required String email,
  required String role,
  required VoidCallback onEdit,
}) {
  final initials = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .take(2)
      .map((part) => part.characters.first.toUpperCase())
      .join();
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(22),
    decoration: brandSurface(deep: true),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: brandAccent,
              foregroundColor: brandInk,
              child: Text(
                initials.isEmpty ? 'P' : initials,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Spacer(),
            const BrandMark(size: 42, light: true),
          ],
        ),
        gap(18),
        Text(
          name,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: -.8,
          ),
        ),
        if (email.isNotEmpty) ...[
          gap(4),
          Text(
            email,
            style: const TextStyle(color: Color(0xffC5D5D9), fontSize: 13),
          ),
        ],
        gap(12),
        Text(
          role,
          style: const TextStyle(
            color: brandAccent,
            fontWeight: FontWeight.w700,
          ),
        ),
        gap(18),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: Color(0xff6A8587)),
          ),
          onPressed: onEdit,
          icon: const Icon(Icons.edit_outlined, size: 17),
          label: const Text('Edit Profile'),
        ),
      ],
    ),
  );
}
