import 'package:material_ui/material_ui.dart';

import '../../../core/formatting/duration_format.dart';
import '../domain/app_rule.dart';
import '../domain/managed_app.dart';
import 'schedules_controller.dart';

/// Edits one app's rule: always blocked, or allowed on some days, optionally
/// only between two times and for a limited time per day.
class RuleEditorScreen extends StatefulWidget {
  const RuleEditorScreen({
    super.key,
    required this.app,
    required this.controller,
  });

  final ManagedApp app;
  final SchedulesController controller;

  @override
  State<RuleEditorScreen> createState() => _RuleEditorScreenState();
}

class _RuleEditorScreenState extends State<RuleEditorScreen> {
  // "After school", when a parent first restricts the hours.
  static const _defaultStart = 15 * 60;
  static const _defaultEnd = 18 * 60;

  late bool _allowed = !widget.app.rule.isAlwaysBlocked;
  // What "Allowed at set times" starts from.
  late final AppRule _initial = widget.app.rule.isAlwaysBlocked
      ? AppRule.defaultAllowed
      : widget.app.rule;
  late final Set<int> _days = {..._initial.allowedDays};
  late int? _start = _initial.startMinute;
  late int? _end = _initial.endMinute;

  // Limits: one for every day, or one per weekday. Both are kept while editing,
  // so switching back and forth loses nothing.
  late final Set<int?> _initialLimits = {
    for (final day in _initial.allowedDays) _initial.limitFor(day),
  };
  late bool _sameEveryDay = _initialLimits.length <= 1;
  late int? _commonLimit = _sameEveryDay ? _initialLimits.firstOrNull : 60;
  late final Map<int, int?> _dayLimits = {
    for (var day = 1; day <= 7; day++)
      day: _sameEveryDay ? _commonLimit : _initial.limitFor(day),
  };
  bool _saving = false;

  AppRule get _rule => _allowed
      ? AppRule(
          allowedDays: _days,
          startMinute: _start,
          endMinute: _end,
          dailyLimits: {
            for (final day in _days)
              day: ?(_sameEveryDay ? _commonLimit : _dayLimits[day]),
          },
        )
      : AppRule.alwaysBlocked;

  void _setSameEveryDay(bool same) => setState(() {
    _sameEveryDay = same;
    if (same) return;
    // Start every day from the common limit, then adjust single days.
    for (var day = 1; day <= 7; day++) {
      _dayLimits[day] = _commonLimit;
    }
  });

  String? get _validationError => _allowed && _days.isEmpty
      ? 'Pick at least one day.'
      : _rule.validationError;

  Future<void> _pickTime({required bool start}) async {
    final current = (start ? _start : _end)!;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked == null) return;
    setState(() {
      final minute = picked.hour * 60 + picked.minute;
      if (start) {
        _start = minute;
      } else {
        _end = minute;
      }
    });
  }

  Future<void> _save() async {
    if (_validationError != null) return;
    setState(() => _saving = true);
    final saved = await widget.controller.saveRule(
      widget.app.packageName,
      _rule,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved) {
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save: ${widget.controller.error}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = _validationError;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.app.label),
        actions: [
          TextButton(
            onPressed: _saving || error != null ? null : _save,
            child: const Text('SAVE'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Always blocked')),
              ButtonSegment(value: true, label: Text('Allowed at set times')),
            ],
            selected: {_allowed},
            onSelectionChanged: (selection) =>
                setState(() => _allowed = selection.first),
          ),
          if (_allowed) ...[
            const SizedBox(height: 24),
            Text('Days', style: textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (var day = 1; day <= 7; day++)
                  FilterChip(
                    label: Text(AppRule.dayNames[day - 1]),
                    selected: _days.contains(day),
                    onSelected: (selected) => setState(
                      () => selected ? _days.add(day) : _days.remove(day),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Hours', style: textTheme.titleSmall),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('All day'),
              value: _start == null,
              onChanged: (allDay) => setState(() {
                _start = allDay ? null : _defaultStart;
                _end = allDay ? null : _defaultEnd;
              }),
            ),
            if (_start != null && _end != null) ...[
              _TimeTile(
                label: 'From',
                minute: _start!,
                onTap: () => _pickTime(start: true),
              ),
              _TimeTile(
                label: 'Until',
                minute: _end!,
                onTap: () => _pickTime(start: false),
              ),
            ],
            const SizedBox(height: 16),
            Text('Daily time limit', style: textTheme.titleSmall),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Same limit every day'),
              value: _sameEveryDay,
              onChanged: _setSameEveryDay,
            ),
            if (_sameEveryDay)
              _LimitDropdown(
                value: _commonLimit,
                onChanged: (minutes) => setState(() => _commonLimit = minutes),
              )
            else
              for (final day in _days.toList()..sort())
                Row(
                  children: [
                    SizedBox(width: 56, child: Text(AppRule.dayNames[day - 1])),
                    Expanded(
                      child: _LimitDropdown(
                        key: ValueKey('limit-$day'),
                        value: _dayLimits[day],
                        onChanged: (minutes) =>
                            setState(() => _dayLimits[day] = minutes),
                      ),
                    ),
                  ],
                ),
          ],
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: error == null
                  ? Text(_rule.summary)
                  : Text(
                      error,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
            ),
          ),
          if (_allowed)
            Text(
              [
                if (_rule.dailyLimits.isNotEmpty)
                  'A limit counts all the time the app was open that day, '
                      'and needs Usage access (Permissions).',
                'A warning appears 5 minutes before the app closes.',
              ].join(' '),
            ),
        ],
      ),
    );
  }
}

class _LimitDropdown extends StatelessWidget {
  const _LimitDropdown({
    super.key,
    required this.value,
    required this.onChanged,
  });

  static const _choices = [15, 30, 45, 60, 90, 120, 180, 240];

  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButton<int?>(
    isExpanded: true,
    value: value,
    items: [
      const DropdownMenuItem(value: null, child: Text('No limit')),
      // ?value keeps a limit that isn't one of the choices selectable.
      for (final minutes in {..._choices, ?value})
        DropdownMenuItem(
          value: minutes,
          child: Text('${formatMinutes(minutes)} a day'),
        ),
    ],
    onChanged: onChanged,
  );
}

class _TimeTile extends StatelessWidget {
  const _TimeTile({
    required this.label,
    required this.minute,
    required this.onTap,
  });

  final String label;
  final int minute;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    trailing: Text(
      formatClock(minute),
      style: Theme.of(context).textTheme.titleMedium,
    ),
    onTap: onTap,
  );
}
