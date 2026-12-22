// Keep SDK Material types for this repair; migrate the package separately.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/widgets/ui.dart';
import '../../data/local_store.dart';

/// Weekly collection settings. All wall-clock times are India Standard Time.
class CollectionSlotsScreen extends StatefulWidget {
  final Store store;
  const CollectionSlotsScreen({super.key, required this.store});

  @override
  State<CollectionSlotsScreen> createState() => _CollectionSlotsScreenState();
}

class _CollectionSlotsScreenState extends State<CollectionSlotsScreen> {
  static const days = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
  static const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const offset = Duration(hours: 5, minutes: 30);
  final hours = <String, Map<String, int>?>{};
  final paused = <String>{};
  int duration = 30, capacity = 4, lead = 0;
  bool loading = true, saving = false;
  String? failure;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      failure = null;
    });
    try {
      final result =
          await widget.store.request('GET', '/operator/schedule') as Map;
      if (!mounted) return;
      final weekly = result['hours'] as Map;
      setState(() {
        duration = result['duration'] as int;
        capacity = result['capacity'] as int;
        lead = result['lead'] as int;
        for (final day in days) {
          final value = weekly[day] as Map?;
          hours[day] = value == null
              ? null
              : {'open': value['open'] as int, 'close': value['close'] as int};
        }
        paused
          ..clear()
          ..addAll((result['paused'] as List).cast<String>());
        loading = false;
      });
    } catch (error) {
      if (mounted)
        setState(() {
          failure = error.toString().replaceFirst('Exception: ', '');
          loading = false;
        });
    }
  }

  String clock(int minutes) {
    if (minutes == 1440) return 'Midnight';
    final hour = minutes ~/ 60;
    return '${hour % 12 == 0 ? 12 : hour % 12}:${(minutes % 60).toString().padLeft(2, '0')} ${hour < 12 ? 'AM' : 'PM'}';
  }

  bool validPause(String value) {
    final time = DateTime.tryParse(value)?.toUtc();
    if (time == null || !time.isAfter(DateTime.now().toUtc())) return false;
    final local = time.add(offset);
    final h = hours[days[local.weekday - 1]];
    final minutes = local.hour * 60 + local.minute;
    return h != null &&
        minutes >= h['open']! &&
        minutes + duration <= h['close']! &&
        (minutes - h['open']!) % duration == 0;
  }

  Future<void> editHours(String day, String label) async {
    final current = hours[day];
    if (current == null) return;
    var open = current['open']!, close = current['close']!;
    final result = await showDialog<Map<String, int>>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          scrollable: true,
          title: Text('$label · opening hours'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: open,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Opens (IST)'),
                items: [
                  for (var i = 0; i < 1440; i += 15)
                    DropdownMenuItem(value: i, child: Text(clock(i))),
                ],
                onChanged: (value) => update(() => open = value!),
              ),
              gap(12),
              DropdownButtonFormField<int>(
                initialValue: close,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Closes (IST)'),
                items: [
                  for (var i = 15; i <= 1440; i += 15)
                    DropdownMenuItem(value: i, child: Text(clock(i))),
                ],
                onChanged: (value) => update(() => close = value!),
              ),
              if (close - open < duration)
                const Text('Allow at least one full collection slot.'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: close - open < duration
                  ? null
                  : () => Navigator.pop(dialog, {'open': open, 'close': close}),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    if (mounted && result != null) setState(() => hours[day] = result);
  }

  List<String> todaySlots() {
    final now = DateTime.now().toUtc();
    final local = now.add(offset);
    final h = hours[days[local.weekday - 1]];
    if (h == null) return [];
    final midnight = DateTime.utc(
      local.year,
      local.month,
      local.day,
    ).subtract(offset);
    return [
      for (var i = h['open']!; i + duration <= h['close']!; i += duration)
        if (midnight.add(Duration(minutes: i)).isAfter(now) &&
            !midnight
                .add(Duration(minutes: i))
                .isBefore(now.add(Duration(minutes: lead))))
          midnight.add(Duration(minutes: i)).toIso8601String(),
    ];
  }

  Future<void> save() async {
    if (saving) return;
    if (hours.values.any(
      (h) => h != null && h['close']! - h['open']! < duration,
    )) {
      notice(context, 'Opening hours must fit at least one complete slot.');
      return;
    }
    setState(() => saving = true);
    try {
      await widget.store.request('PUT', '/operator/schedule', {
        'duration': duration,
        'capacity': capacity,
        'lead': lead,
        'hours': hours,
        'paused': paused.where(validPause).toList(),
      });
      if (!mounted) return;
      notice(context, 'Collection settings saved.');
      Navigator.pop(context);
    } catch (error) {
      if (mounted)
        notice(context, error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final slots = loading || failure != null ? <String>[] : todaySlots();
    return Scaffold(
      appBar: AppBar(title: const Text('Collection slots')),
      bottomNavigationBar: loading || failure != null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(16),
              child: full(
                saving ? 'Saving…' : 'Save slots',
                saving ? null : save,
              ),
            ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : failure != null
          ? ListView(
              padding: const EdgeInsets.all(20),
              children: [Text(failure!), gap(12), full('Retry', load)],
            )
          : SafeArea(
              child: AbsorbPointer(
                absorbing: saving,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    panel(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          eyebrow('SLOT LENGTH'),
                          gap(8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              for (final value in [15, 30, 60])
                                ChoiceChip(
                                  label: Text('$value min'),
                                  selected: duration == value,
                                  onSelected: (_) =>
                                      setState(() => duration = value),
                                ),
                            ],
                          ),
                          gap(12),
                          bold('Orders per slot'),
                          sub('Customers cannot book a full slot.'),
                          Row(
                            children: [
                              IconButton(
                                tooltip: 'Decrease capacity',
                                onPressed: capacity > 1
                                    ? () => setState(() => capacity--)
                                    : null,
                                icon: const Icon(Icons.remove),
                              ),
                              Expanded(
                                child: Text(
                                  '$capacity',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Increase capacity',
                                onPressed: capacity < 50
                                    ? () => setState(() => capacity++)
                                    : null,
                                icon: const Icon(Icons.add),
                              ),
                            ],
                          ),
                          gap(8),
                          DropdownButtonFormField<int>(
                            initialValue: lead,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Prepare before slot',
                            ),
                            items: [
                              for (final value in [0, 15, 30, 60, 120])
                                DropdownMenuItem(
                                  value: value,
                                  child: Text('$value min'),
                                ),
                            ],
                            onChanged: (value) => setState(() => lead = value!),
                          ),
                        ],
                      ),
                    ),
                    gap(20),
                    eyebrow('WEEKLY HOURS · IST'),
                    gap(10),
                    panel(
                      Column(
                        children: [
                          for (var i = 0; i < days.length; i++) ...[
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(labels[i]),
                              subtitle: hours[days[i]] == null
                                  ? const Text('Closed')
                                  : InkWell(
                                      onTap: () =>
                                          editHours(days[i], labels[i]),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 8,
                                        ),
                                        child: Text(
                                          '${clock(hours[days[i]]!['open']!)} – ${clock(hours[days[i]]!['close']!)} · Edit',
                                        ),
                                      ),
                                    ),
                              value: hours[days[i]] != null,
                              onChanged: (open) => setState(
                                () => hours[days[i]] = open
                                    ? {'open': 540, 'close': 1260}
                                    : null,
                              ),
                            ),
                            if (i < days.length - 1) const Divider(height: 1),
                          ],
                        ],
                      ),
                    ),
                    gap(20),
                    eyebrow('TODAY’S SLOTS · TAP TO PAUSE'),
                    gap(8),
                    sub(
                      'Pausing stops new bookings, not existing orders. Pauses outside changed hours are removed on save.',
                    ),
                    gap(12),
                    if (slots.isEmpty)
                      panel(const Text('No upcoming collection slots today.')),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final slot in slots)
                          FilterChip(
                            label: Text(
                              clock(
                                DateTime.parse(slot).toUtc().add(offset).hour *
                                        60 +
                                    DateTime.parse(slot)
                                        .toUtc()
                                        .add(offset)
                                        .minute,
                              ),
                            ),
                            selected: paused.contains(slot),
                            onSelected: (selected) => setState(() {
                              if (selected) {
                                paused.add(slot);
                              } else {
                                paused.remove(slot);
                              }
                            }),
                          ),
                      ],
                    ),
                    gap(16),
                  ],
                ),
              ),
            ),
    );
  }
}
