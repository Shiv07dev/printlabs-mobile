import 'dart:typed_data';

// Keep SDK Material types for this repair; migrate the package separately.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../models/print_selection.dart';

ColorFilter _pageColourFilter(double grey) {
  final r = .2126 * grey;
  final g = .7152 * grey;
  final b = .0722 * grey;
  final keep = 1 - grey;
  return ColorFilter.matrix([
    r + keep,
    g,
    b,
    0,
    0,
    r,
    g + keep,
    b,
    0,
    0,
    r,
    g,
    b + keep,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ]);
}

class PrintSettings extends StatefulWidget {
  const PrintSettings({
    super.key,
    required this.selection,
    required this.thumbnails,
    required this.names,
    required this.onChanged,
  });
  final PrintSelection selection;
  final List<Uint8List> thumbnails;
  final String names;
  final VoidCallback onChanged;
  @override
  State<PrintSettings> createState() => _PrintSettingsState();
}

class _PrintSettingsState extends State<PrintSettings> {
  bool colourMode = false;
  PrintSelection get config => widget.selection;
  void update(VoidCallback callback) {
    setState(callback);
    widget.onChanged();
  }

  Future<void> chooseRange() async {
    String input = '';
    final range = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Page range'),
        content: TextField(
          onChanged: (value) => input = value,
          decoration: const InputDecoration(hintText: '1-3, 5, 8-10'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, input),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (range == null || !mounted) return;
    if (!config.applyRange(range)) {
      notice(
        context,
        'Invalid page range. Choose pages from 1 to ${config.included.length}.',
      );
      return;
    }
    update(() {});
  }

  Future<void> preview(int i) async {
    await Navigator.push(
      context,
      slide(
        PagePreview(
          index: i,
          bytes: widget.thumbnails[i],
          selection: config,
          onChanged: () {
            if (mounted) update(() {});
          },
        ),
      ),
    );
  }

  Widget choices(
    String value,
    List<String> values,
    ValueChanged<String> callback,
  ) => Wrap(
    spacing: 6,
    runSpacing: 4,
    children: [
      for (final item in values)
        ChoiceChip(
          label: Text(item),
          selected: value == item,
          onSelected: (_) => update(() => callback(item)),
        ),
    ],
  );
  Widget thumb(int i) {
    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 180),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: config.included[i] ? referenceBlue : Colors.transparent,
          width: config.included[i] ? 2 : 1,
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => update(() {
                if (colourMode) {
                  if (config.included[i]) config.colour[i] = !config.colour[i];
                } else {
                  config.included[i] = !config.included[i];
                }
              }),
              onLongPress: () => preview(i),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Opacity(
                    opacity: 1,
                    child: TweenAnimationBuilder<double>(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      tween: Tween(end: config.colour[i] ? 0 : 1),
                      child: Image.memory(
                        widget.thumbnails[i],
                        fit: BoxFit.contain,
                      ),
                      builder: (_, value, child) => ColorFiltered(
                        colorFilter: _pageColourFilter(value),
                        child: child,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          InkWell(
            onTap: config.included[i]
                ? () => update(() => config.colour[i] = !config.colour[i])
                : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${i + 1}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: badge(
                        config.colour[i] ? 'CLR' : 'B&W',
                        color: config.colour[i] ? orange : violet,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget preferenceLabel(String label) => Text(
    label,
    style: const TextStyle(
      color: Color(0xffBBBBBB),
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 1,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading(widget.names),
        gap(22),
        if (!colourMode)
          Wrap(
            spacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              InkWell(
                onTap: () => update(
                  () => config.included = List.filled(
                    config.included.length,
                    config.count != config.included.length,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 28,
                      height: 40,
                      child: Checkbox(
                        value: config.count == config.included.length,
                        onChanged: (value) => update(
                          () => config.included = List.filled(
                            config.included.length,
                            value ?? false,
                          ),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                    const Flexible(child: Text('Select all')),
                  ],
                ),
              ),
              OutlinedButton(
                onPressed: chooseRange,
                child: const Text('Select from'),
              ),
            ],
          )
        else
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: () => update(
                  () => config.colour = List.filled(config.colour.length, true),
                ),
                child: const Text('All colour'),
              ),
              TextButton(
                onPressed: () => update(
                  () =>
                      config.colour = List.filled(config.colour.length, false),
                ),
                child: const Text('All B&W'),
              ),
            ],
          ),
        gap(8),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Pages')),
            ButtonSegment(value: true, label: Text('Colour')),
          ],
          selected: {colourMode},
          onSelectionChanged: (value) =>
              setState(() => colourMode = value.first),
        ),
        gap(10),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              child: Text(
                '${config.count} of ${config.included.length} pages',
                key: ValueKey(config.count),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            badge('${config.colourCount} colour', color: orange),
            badge('${config.count - config.colourCount} B&W'),
          ],
        ),
        gap(6),
        sub(
          'Tap a page to ${colourMode ? 'change colour' : 'include or skip'}. Long-press to zoom.',
        ),
        gap(12),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth > 570
                ? 4
                : MediaQuery.textScalerOf(context).scale(1) > 1.6
                ? 2
                : 3;
            final ratio = MediaQuery.textScalerOf(context).scale(1) > 1.15
                ? .62
                : .69;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: widget.thumbnails.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                childAspectRatio: ratio,
                crossAxisSpacing: 14,
                mainAxisSpacing: 18,
              ),
              itemBuilder: (_, i) => thumb(i),
            );
          },
        ),
        gap(16),
        Theme(
          data: buildTheme(true),
          child: Material(
            color: Colors.black,
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Preferences',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    gap(8),
                    const Divider(),
                    Row(
                      children: [
                        const Expanded(child: Text('Copy Count')),
                        IconButton(
                          onPressed: config.copies > 1
                              ? () => update(() => config.copies--)
                              : null,
                          color: Colors.white,
                          icon: const Icon(Icons.remove),
                        ),
                        Text(
                          '${config.copies}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        IconButton(
                          onPressed: config.copies < 30
                              ? () => update(() => config.copies++)
                              : null,
                          color: Colors.white,
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Both Side'),
                      value: config.sides == 'Double-sided',
                      onChanged: (value) => update(
                        () => config.sides = value
                            ? 'Double-sided'
                            : 'Single-sided',
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Make it Color'),
                      subtitle: const Text(
                        'Apply to all selected pages',
                        style: TextStyle(fontSize: 10, color: Colors.grey),
                      ),
                      value:
                          config.count > 0 &&
                          config.colourCount == config.count,
                      onChanged: (value) => update(() {
                        for (int i = 0; i < config.included.length; i++) {
                          if (config.included[i]) config.colour[i] = value;
                        }
                      }),
                    ),
                    const Divider(),
                    const Text(
                      'Advanced print settings',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    gap(18),
                    preferenceLabel('PAPER SIZE'),
                    gap(8),
                    choices(config.paper, [
                      'A4',
                      'A3',
                      'A5',
                      'Letter',
                      'Legal',
                    ], (v) => config.paper = v),
                    gap(14),
                    preferenceLabel('ORIENTATION'),
                    gap(6),
                    choices(config.orientation, [
                      'Portrait',
                      'Landscape',
                    ], (v) => config.orientation = v),
                    gap(14),
                    preferenceLabel('PAGES PER SIDE'),
                    gap(6),
                    choices(config.perSheet, [
                      '1',
                      '2',
                      '4',
                    ], (v) => config.perSheet = v),

                    if (config.sides == 'Double-sided') ...[
                      gap(10),
                      preferenceLabel('DUPLEX EDGE'),
                      choices(config.binding, [
                        'Long edge',
                        'Short edge',
                      ], (v) => config.binding = v),
                    ],
                    gap(10),
                    preferenceLabel('SCALING'),
                    choices(config.scaling, [
                      'Fit to page',
                      'Shrink only',
                    ], (v) => config.scaling = v),
                    gap(10),
                    preferenceLabel('COLLATION'),
                    choices(
                      config.collated ? 'Collated' : 'Uncollated',
                      ['Collated', 'Uncollated'],
                      (v) {
                        config.collated = v == 'Collated';
                        if (!config.collated) config.finishing = 'None';
                      },
                    ),
                    if (config.collated) ...[
                      gap(10),
                      preferenceLabel('FINISHING'),
                      choices(config.finishing, [
                        'None',
                        'Staple',
                        'Comb binding',
                        'Spiral binding',
                        'Lamination',
                      ], (v) => config.finishing = v),
                    ],
                    const Divider(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class PagePreview extends StatefulWidget {
  const PagePreview({
    super.key,
    required this.index,
    required this.bytes,
    required this.selection,
    required this.onChanged,
  });
  final int index;
  final Uint8List bytes;
  final PrintSelection selection;
  final VoidCallback onChanged;
  @override
  State<PagePreview> createState() => _PagePreviewState();
}

class _PagePreviewState extends State<PagePreview> {
  void change(VoidCallback callback) {
    setState(callback);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.selection;
    final i = widget.index;
    return Scaffold(
      backgroundColor: navy,
      appBar: AppBar(
        backgroundColor: navy,
        foregroundColor: cream,
        title: Text('Page ${i + 1}', style: const TextStyle(color: cream)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 5,
                  child: ColorFiltered(
                    colorFilter: _pageColourFilter(config.colour[i] ? 0 : 1),
                    child: Image.memory(widget.bytes, fit: BoxFit.contain),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text(
                      'Print this page',
                      style: TextStyle(color: cream),
                    ),
                    value: config.included[i],
                    onChanged: (v) => change(() => config.included[i] = v),
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Colour'),
                        selected: config.colour[i],
                        onSelected: (_) =>
                            change(() => config.colour[i] = true),
                      ),
                      ChoiceChip(
                        label: const Text('B&W'),
                        selected: !config.colour[i],
                        onSelected: (_) =>
                            change(() => config.colour[i] = false),
                      ),
                    ],
                  ),
                  const Text('Pinch to zoom', style: TextStyle(color: mint)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
