import 'package:material_ui/material_ui.dart';

import '../../../core/formatting/duration_format.dart';
import '../../../core/ui/app_tokens.dart';
import '../../../core/ui/cards.dart';
import '../../../core/ui/tone.dart';
import '../../subscription/presentation/paywall_screen.dart';
import '../../subscription/presentation/premium_scope.dart';
import '../domain/app_rule.dart';
import '../domain/managed_app.dart';
import 'schedules_controller.dart';

/// The four kinds of rule a parent can pick, so the screen only shows the
/// settings that matter for the one they chose.
enum _Mode {
  blocked(Icons.block_rounded, 'Always blocked', 'It stays closed.'),
  times(
    Icons.schedule_rounded,
    'Only at set times',
    'Choose the days and hours it can be played.',
  ),
  limit(
    Icons.hourglass_bottom_rounded,
    'A daily time limit',
    'Up to a set time each day, whenever they like.',
  ),
  both(
    Icons.more_time_rounded,
    'Set times and a limit',
    'Only at set times, and only for so long.',
  );

  const _Mode(this.icon, this.title, this.description);

  final IconData icon;
  final String title;
  final String description;

  bool get hasTimes => this == times || this == both;
  bool get hasLimit => this == limit || this == both;

  static _Mode of(AppRule rule) {
    if (rule.isAlwaysBlocked) return blocked;
    final hasLimit = rule.allowedDays.any((day) => rule.limitFor(day) != null);
    final restricted = rule.allowedDays.length < 7 || !rule.isAllDay;
    if (hasLimit) return restricted ? both : limit;
    return times;
  }
}

/// Edits one app's rule. The parent first picks what should happen (always
/// blocked, set times, a daily limit or both), then only fills in that part.
/// A sentence at the bottom always says what the rule means.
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
  static const _defaultLimit = 60;
  static const _everyDay = {1, 2, 3, 4, 5, 6, 7};

  late _Mode _mode = _Mode.of(widget.app.rule);

  // Every part keeps its value while the parent switches between kinds, so
  // trying another kind and coming back loses nothing.
  late final AppRule _initial = widget.app.rule.isAlwaysBlocked
      ? AppRule.defaultAllowed
      : widget.app.rule;
  late final Set<int> _days = {..._initial.allowedDays};
  late int? _start = _initial.startMinute;
  late int? _end = _initial.endMinute;

  // Limits: one for every day, or one per weekday.
  late final Set<int?> _initialLimits = {
    for (final day in _initial.allowedDays) _initial.limitFor(day),
  };
  late bool _perDay = _initialLimits.length > 1;
  late int _commonLimit =
      (_perDay ? null : _initialLimits.firstOrNull) ?? _defaultLimit;
  late final Map<int, int?> _dayLimits = {
    for (final day in _everyDay)
      day: _perDay ? _initial.limitFor(day) : _commonLimit,
  };
  bool _saving = false;

  String get _appName => widget.app.label;

  AppRule get _rule => switch (_mode) {
    _Mode.blocked => AppRule.alwaysBlocked,
    _Mode.times => AppRule(
      allowedDays: _days,
      startMinute: _start,
      endMinute: _end,
    ),
    _Mode.limit => AppRule(
      allowedDays: _everyDay,
      dailyLimits: _limitsFor(_everyDay),
    ),
    _Mode.both => AppRule(
      allowedDays: _days,
      startMinute: _start,
      endMinute: _end,
      dailyLimits: _limitsFor(_days),
    ),
  };

  Map<int, int> _limitsFor(Set<int> days) => {
    for (final day in days) day: ?(_perDay ? _dayLimits[day] : _commonLimit),
  };

  String? get _validationError {
    if (_mode.hasTimes && _days.isEmpty) return 'Pick at least one day.';
    if (_mode == _Mode.times && _days.length == 7 && _start == null) {
      return 'That’s any time. Pick fewer days or set the hours.';
    }
    if (_mode == _Mode.limit && _rule.dailyLimits.isEmpty) {
      return 'Choose a time for at least one day.';
    }
    return _rule.validationError;
  }

  /// The hours end before any limit could run out, so the limit does nothing.
  bool get _limitNeverReached {
    final rule = _rule;
    final window = rule.windowMinutes;
    if (!_mode.hasLimit || window == null || rule.dailyLimits.isEmpty) {
      return false;
    }
    return rule.dailyLimits.values.every((limit) => limit >= window);
  }

  Future<void> _selectMode(_Mode mode) async {
    if (mode != _Mode.blocked &&
        !await requirePremium(context, PaywallReason.timeRules)) {
      return;
    }
    if (!mounted) return;
    setState(() => _applyMode(mode));
  }

  void _applyMode(_Mode mode) {
    _mode = mode;
    // "Set times" with every day and no hours would mean any time; start
    // from after-school hours instead.
    if (mode.hasTimes && _days.length == 7 && _start == null) {
      _start = _defaultStart;
      _end = _defaultEnd;
    }
  }

  void _setPerDay(bool perDay) => setState(() {
    _perDay = perDay;
    if (!perDay) return;
    // Start every day from the common limit, then adjust single days.
    for (final day in _everyDay) {
      _dayLimits[day] = _commonLimit;
    }
  });

  void _setDays(Set<int> days) => setState(() {
    _days
      ..clear()
      ..addAll(days);
  });

  Future<void> _pickTime({required bool start}) async {
    final current = (start ? _start : _end)!;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
      helpText: start ? 'PLAYING CAN START AT' : 'PLAYING ENDS AT',
      // AM/PM, like every time shown in the app.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false),
        child: child!,
      ),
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
    if (_mode != _Mode.blocked &&
        !await requirePremium(context, PaywallReason.timeRules)) {
      return;
    }
    if (!mounted) return;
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
    final premium = PremiumScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(_appName)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.edge,
          AppSpace.xxs,
          AppSpace.edge,
          AppSpace.edge,
        ),
        children: [
          if (_mode != _Mode.blocked && !premium.isPremium) ...[
            NoteCard(
              tone: Tone.attention,
              icon: Icons.pause_circle_outline,
              text:
                  'These times and limits are paused because Premium is off. '
                  'Until then,  is always blocked.',
            ),
            const SizedBox(height: AppSpace.md),
          ],
          Text('How can it be played?', style: AppText.section),
          const SizedBox(height: AppSpace.sm),
          for (final mode in _Mode.values) ...[
            _ModeCard(
              mode: mode,
              selected: mode == _mode,
              needsPremium: mode != _Mode.blocked && !premium.isPremium,
              onTap: () => _selectMode(mode),
            ),
            const SizedBox(height: 10),
          ],
          if (_mode.hasTimes) ...[
            const SizedBox(height: AppSpace.md),
            _Section(
              step: 1,
              title: 'When can it be played?',
              children: _timesControls(),
            ),
          ],
          if (_mode.hasLimit) ...[
            const SizedBox(height: AppSpace.md),
            _Section(
              step: _mode == _Mode.both ? 2 : 1,
              title: 'How long each day?',
              subtitle: _mode == _Mode.both
                  ? 'Counted only during the hours above.'
                  : 'At any time of day, until it’s used up.',
              children: _limitControls(),
            ),
          ],
          const SizedBox(height: AppSpace.lg),
          _Summary(
            text: error ?? _rule.sentenceFor(_appName),
            isError: error != null,
          ),
          if (error == null && _limitNeverReached) ...[
            const SizedBox(height: AppSpace.sm),
            const NoteCard(
              tone: Tone.attention,
              text:
                  'The hours are shorter than the limit, so the limit is '
                  'never reached. Choose a shorter time or longer hours.',
            ),
          ],
          if (_mode != _Mode.blocked) ...[
            const SizedBox(height: AppSpace.sm),
            Text(
              [
                if (_mode.hasLimit)
                  'Time limits need Usage access (Phone permissions).',
                'A warning appears 5 minutes and 1 minute before it closes.',
              ].join(' '),
              style: AppText.small.copyWith(fontSize: 14),
            ),
          ],
        ],
      ),
      // The padding sits inside the safe area, so there is always room between
      // the button and the phone's navigation bar or gesture handle.
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.edge,
            AppSpace.xs,
            AppSpace.edge,
            AppSpace.lg,
          ),
          child: FilledButton(
            onPressed: _saving || error != null ? null : _save,
            child: const Text('Save'),
          ),
        ),
      ),
    );
  }

  List<Widget> _timesControls() {
    final allDay = _start == null || _end == null;
    return [
      Text('Days', style: AppText.labelSmall),
      const SizedBox(height: AppSpace.xs),
      Wrap(
        spacing: AppSpace.xs,
        runSpacing: AppSpace.xs,
        children: [
          for (var day = 1; day <= 7; day++)
            _DayToggle(
              label: AppRule.dayNames[day - 1],
              selected: _days.contains(day),
              onTap: () => setState(
                () => _days.contains(day) ? _days.remove(day) : _days.add(day),
              ),
            ),
        ],
      ),
      const SizedBox(height: AppSpace.xxs),
      Wrap(
        children: [
          for (final (label, days) in [
            ('Every day', _everyDay),
            ('Mon–Fri', {1, 2, 3, 4, 5}),
            ('Weekends', {6, 7}),
          ])
            TextButton(onPressed: () => _setDays(days), child: Text(label)),
        ],
      ),
      const SizedBox(height: AppSpace.sm),
      Text('Hours', style: AppText.labelSmall),
      const SizedBox(height: AppSpace.xs),
      SizedBox(
        width: double.infinity,
        child: SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: true, label: Text('All day')),
            ButtonSegment(value: false, label: Text('Set hours')),
          ],
          selected: {allDay},
          onSelectionChanged: (selection) => setState(() {
            final toAllDay = selection.first;
            _start = toAllDay ? null : _defaultStart;
            _end = toAllDay ? null : _defaultEnd;
          }),
        ),
      ),
      if (!allDay) ...[
        const SizedBox(height: AppSpace.sm),
        Row(
          children: [
            Expanded(
              child: _TimeBox(
                label: 'From',
                minute: _start!,
                onTap: () => _pickTime(start: true),
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: _TimeBox(
                label: 'Until',
                minute: _end!,
                onTap: () => _pickTime(start: false),
              ),
            ),
          ],
        ),
      ],
    ];
  }

  List<Widget> _limitControls() {
    final days = _mode == _Mode.both
        ? (_days.toList()..sort())
        : [1, 2, 3, 4, 5, 6, 7];
    return [
      if (!_perDay)
        Wrap(
          spacing: AppSpace.xs,
          runSpacing: AppSpace.xs,
          children: [
            // A stored limit that isn't one of the choices stays selectable.
            for (final minutes in ({
              ..._LimitChoices.minutes,
              _commonLimit,
            }.toList()..sort()))
              ChoiceChip(
                label: Text(formatMinutes(minutes)),
                selected: _commonLimit == minutes,
                showCheckmark: false,
                // Same look as the selected days: clearly chosen.
                selectedColor: AppColors.plum,
                labelStyle: AppText.labelSmall.copyWith(
                  color: _commonLimit == minutes
                      ? AppColors.surface
                      : AppColors.ink,
                ),
                onSelected: (_) => setState(() => _commonLimit = minutes),
              ),
          ],
        )
      else
        for (final day in days)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xxs),
            child: Row(
              children: [
                SizedBox(
                  width: 56,
                  child: Text(
                    AppRule.dayNames[day - 1],
                    style: AppText.labelSmall,
                  ),
                ),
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
          ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('A different time on some days'),
        subtitle: const Text('For example, more at weekends'),
        value: _perDay,
        onChanged: _setPerDay,
      ),
    ];
  }
}

abstract final class _LimitChoices {
  // TEMPORARY: 2 min is for testing. Remove before sharing the app.
  static const minutes = [2, 15, 30, 45, 60, 90, 120, 180, 240];
}

/// One kind of rule, as a large tappable card with a radio mark.
class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.mode,
    required this.selected,
    required this.onTap,
    this.needsPremium = false,
  });

  final _Mode mode;
  final bool selected;

  /// Shows a "Premium" badge: choosing it opens the paywall.
  final bool needsPremium;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.row),
      side: BorderSide(
        color: selected ? AppColors.plum : AppColors.cardBorder,
        width: selected ? 2 : 1,
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.lilac : AppColors.surface,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: selected ? AppColors.plum : AppColors.lilac,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    mode.icon,
                    size: 22,
                    color: selected ? AppColors.surface : AppColors.plum,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: AppSpace.xs,
                        runSpacing: AppSpace.xxs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(mode.title, style: AppText.label),
                          if (needsPremium) const _PremiumBadge(),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        mode.description,
                        style: AppText.body.copyWith(
                          fontSize: 14,
                          height: 20 / 14,
                          color: AppColors.body,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.xs),
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected ? AppColors.plum : AppColors.buttonBorder,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A numbered group of settings: "1 When can it be played?".
class _Section extends StatelessWidget {
  const _Section({
    required this.step,
    required this.title,
    required this.children,
    this.subtitle,
  });

  final int step;
  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      radius: AppRadius.row,
      padding: const EdgeInsets.fromLTRB(
        AppSpace.md,
        AppSpace.md,
        AppSpace.md,
        AppSpace.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StepNumber(number: step, size: 26),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: AppText.section)),
            ],
          ),
          if (subtitle case final subtitle?) ...[
            const SizedBox(height: AppSpace.xxs),
            Padding(
              padding: const EdgeInsets.only(left: 36),
              child: Text(
                subtitle,
                style: AppText.body.copyWith(
                  fontSize: 14,
                  height: 20 / 14,
                  color: AppColors.body,
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpace.md),
          ...children,
        ],
      ),
    );
  }
}

/// A day of the week that can be switched on and off.
class _DayToggle extends StatelessWidget {
  const _DayToggle({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: AppColors.plum,
      labelStyle: AppText.labelSmall.copyWith(
        color: selected ? AppColors.surface : AppColors.ink,
      ),
      onSelected: (_) => onTap(),
    );
  }
}

/// "From 15:00": a tappable box that opens the time picker.
class _TimeBox extends StatelessWidget {
  const _TimeBox({
    required this.label,
    required this.minute,
    required this.onTap,
  });

  final String label;
  final int minute;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.button),
      side: const BorderSide(color: AppColors.buttonBorder),
    );
    return Material(
      color: AppColors.surface,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppText.smallStrong),
              const SizedBox(height: 2),
              Row(
                children: [
                  Expanded(
                    // "12:00 PM" stays on one line, even in a narrow box.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        formatClock(minute),
                        maxLines: 1,
                        style: AppText.title.copyWith(fontSize: 24),
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: AppColors.muted,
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

/// What the rule means, in one sentence; or what is still missing.
class _Summary extends StatelessWidget {
  const _Summary({required this.text, required this.isError});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final tone = isError ? Tone.attention : Tone.brand;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: BorderRadius.circular(AppRadius.row),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.info_outline_rounded,
            color: tone.foreground,
            size: 22,
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isError ? 'Almost there' : 'In short',
                  style: AppText.smallStrong.copyWith(color: tone.foreground),
                ),
                const SizedBox(height: 2),
                Text(
                  text,
                  style: AppText.label.copyWith(color: tone.foreground),
                ),
              ],
            ),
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

  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButton<int?>(
    isExpanded: true,
    value: value,
    items: [
      const DropdownMenuItem(value: null, child: Text('No limit')),
      // ?value keeps a limit that isn't one of the choices selectable.
      for (final minutes in {..._LimitChoices.minutes, ?value})
        DropdownMenuItem(value: minutes, child: Text(formatMinutes(minutes))),
    ],
    onChanged: onChanged,
  );
}

class _PremiumBadge extends StatelessWidget {
  const _PremiumBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: AppColors.plum,
      borderRadius: BorderRadius.circular(100),
    ),
    child: Text(
      'Premium',
      style: AppText.smallStrong.copyWith(color: AppColors.surface),
    ),
  );
}
