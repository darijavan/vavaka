import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../copy.dart';
import '../data/models/prayer.dart';
import '../data/models/prayer_category.dart';
import '../data/prayer_repository.dart';
import '../data/reminders.dart';
import '../theme.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_message.dart';
import '../widgets/search_highlight.dart';
import '../widgets/section_label.dart';
import '../widgets/vavaka_app_bar.dart';

/// "Tsiahy" tab: prayer reminders, as in the Figma "07 · Reminders"
/// (empty) and "07b · Reminders list" frames.
class RemindersScreen extends HookWidget {
  const RemindersScreen({
    super.key,
    required this.reminders,
    required this.repository,
  });

  final Reminders reminders;
  final PrayerRepository repository;

  @override
  Widget build(BuildContext context) {
    final items = useValueListenable(reminders);

    void notifyIfRefused(ReminderResult result) {
      if (resultMessage(result) case final message? when context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    }

    Future<void> edit([Reminder? reminder]) => showDialog<void>(
      context: context,
      builder: (_) => _ReminderEditor(
        reminders: reminders,
        repository: repository,
        reminder: reminder,
      ),
    );

    final addButton = _AddReminderButton(onPressed: edit);

    return VavakaScaffold(
      appBar: const VavakaAppBar(title: PageTitle('Tsiahy')),
      body: (context) => switch (items) {
        null => const SizedBox.shrink(),
        [] => EmptyState(
          icon: Icons.notifications_none,
          message: 'Mametraha fampahatsiahivana mba hivavaka isan’andro.',
          action: addButton,
        ),
        _ => ListView(
          padding: EdgeInsets.only(
            left: MediaQuery.paddingOf(context).left,
            top: 16 + MediaQuery.paddingOf(context).top,
            right: MediaQuery.paddingOf(context).right,
            bottom: 16 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SectionLabel(Copy.remindersLabel),
            ),
            Material(
              color: VavakaColors.of(context).surface,
              child: Column(
                children: [
                  for (final (index, reminder) in items.indexed) ...[
                    if (index > 0)
                      const Divider(height: 1, indent: 8, endIndent: 8),
                    _ReminderRow(
                      reminder: reminder,
                      onEnabledChanged: (enabled) async => notifyIfRefused(
                        await reminders.setEnabled(reminder, enabled),
                      ),
                      onEdit: () => edit(reminder),
                      onDelete: () => reminders.remove(reminder),
                    ),
                  ],
                ],
              ),
            ),
            Padding(padding: const EdgeInsets.all(16), child: addButton),
          ],
        ),
      },
    );
  }
}

/// Why a reminder change was refused; null when it was saved.
String? resultMessage(ReminderResult result) => switch (result) {
  ReminderResult.saved => null,
  ReminderResult.permissionDenied => Copy.permissionDenied,
  ReminderResult.timeInUse => Copy.reminderTimeInUse,
  ReminderResult.tooMany => Copy.tooManyReminders,
};

/// "Isan'andro" for every day, otherwise the weekday names.
String daysLabel(Reminder reminder) => reminder.days == Reminder.everyDay
    ? Copy.daily
    : [for (final d in reminder.weekdays) Copy.weekdays[d - 1]].join(', ');

class _ReminderEditor extends HookWidget {
  const _ReminderEditor({
    required this.reminders,
    required this.repository,
    required this.reminder,
  });

  final Reminders reminders;
  final PrayerRepository repository;
  final Reminder? reminder;

  @override
  Widget build(BuildContext context) {
    final existing = reminder;
    final taken = reminders.value ?? const <Reminder>[];
    // New reminders start at the first free full hour from 06:00.
    final freeHour = [for (var i = 0; i < 24; i++) (6 + i) % 24].firstWhere(
      (h) => !taken.any((r) => r.hour == h && r.minute == 0),
      orElse: () => 6,
    );
    final time = useState(
      TimeOfDay(
        hour: existing?.hour ?? freeHour,
        minute: existing?.minute ?? 0,
      ),
    );
    final label = useTextEditingController(text: existing?.label);
    final prayer = useState(existing?.prayer);
    final days = useState(existing?.days ?? Reminder.everyDay);
    final saving = useState(false);
    final error = useState<String?>(null);

    Future<void> pickPrayer() async {
      FocusScope.of(context).unfocus();
      final selected = await showDialog<Prayer>(
        context: context,
        builder: (_) => _PrayerPicker(repository: repository),
      );
      if (selected != null && context.mounted) {
        prayer.value = (id: selected.id, title: selected.fullTitle);
      }
    }

    Future<void> save() async {
      if (saving.value) return;
      final TimeOfDay(:hour, :minute) = time.value;
      if (reminders.clashes(hour, minute, days.value, except: existing)) {
        error.value = Copy.reminderTimeInUse;
        return;
      }
      saving.value = true;
      error.value = null;
      try {
        final result = existing == null
            ? await reminders.add(
                hour,
                minute,
                label: label.text,
                prayer: prayer.value,
                days: days.value,
              )
            : await reminders.edit(
                existing,
                hour: hour,
                minute: minute,
                label: label.text,
                prayer: prayer.value,
                days: days.value,
              );
        if (!context.mounted) return;
        if (result == ReminderResult.saved) {
          Navigator.of(context).pop();
        } else {
          error.value = resultMessage(result);
        }
      } catch (_) {
        if (context.mounted) error.value = Copy.reminderSaveFailed;
      } finally {
        if (context.mounted) saving.value = false;
      }
    }

    return AlertDialog(
      title: Text(existing == null ? Copy.addReminder : Copy.editReminder),
      scrollable: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: Text(
              Copy.reminderTime,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          // A 24-hour wheel shows only numbers; _WheelLocalizations covers
          // the rest, as Flutter has no Malagasy picker strings.
          SizedBox(
            height: 150,
            child: Semantics(
              container: true,
              label: Copy.reminderTime,
              child: Listener(
                onPointerDown: (_) => FocusScope.of(context).unfocus(),
                child: Opacity(
                  opacity: saving.value ? 0.5 : 1,
                  child: AbsorbPointer(
                    absorbing: saving.value,
                    child: Localizations.override(
                      context: context,
                      delegates: const [_WheelLocalizations.delegate],
                      child: CupertinoDatePicker(
                        mode: CupertinoDatePickerMode.time,
                        use24hFormat: true,
                        initialDateTime: DateTime(
                          2000,
                          1,
                          1,
                          time.value.hour,
                          time.value.minute,
                        ),
                        onDateTimeChanged: (value) {
                          time.value = TimeOfDay.fromDateTime(value);
                          error.value = null;
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          ExcludeSemantics(
            child: Text(
              Copy.reminderDays,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          const SizedBox(height: 8),
          Semantics(
            container: true,
            label: Copy.reminderDays,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var weekday = 1; weekday <= 7; weekday++)
                  FilterChip(
                    showCheckmark: false,
                    label: Text(Copy.weekdays[weekday - 1]),
                    selected: days.value & Reminder.dayBit(weekday) != 0,
                    // The last selected day stays on: a reminder needs a day.
                    onSelected:
                        saving.value || days.value == Reminder.dayBit(weekday)
                        ? null
                        : (_) {
                            days.value ^= Reminder.dayBit(weekday);
                            error.value = null;
                          },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: label,
            enabled: !saving.value,
            decoration: const InputDecoration(
              labelText: Copy.reminderLabel,
              hintText: Copy.reminderTitle,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: saving.value ? null : pickPrayer,
                  icon: const Icon(Icons.menu_book_outlined),
                  label: Text(
                    prayer.value?.title ?? Copy.choosePrayer,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (prayer.value != null)
                IconButton(
                  tooltip: Copy.removePrayer,
                  onPressed: saving.value ? null : () => prayer.value = null,
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
          if (error.value case final message?)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                message,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: saving.value ? null : () => Navigator.of(context).pop(),
          child: const Text(Copy.cancelReminderEdit),
        ),
        FilledButton(
          onPressed: saving.value ? null : save,
          child: const Text(Copy.saveReminder),
        ),
      ],
    );
  }
}

class _ReminderRow extends StatelessWidget {
  const _ReminderRow({
    required this.reminder,
    required this.onEnabledChanged,
    required this.onEdit,
    required this.onDelete,
  });

  final Reminder reminder;
  final ValueChanged<bool> onEnabledChanged;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = VavakaColors.of(context);
    return InkWell(
      onTap: onEdit,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
        child: Row(
          children: [
            // Names the reminder it turns on, for screen readers.
            Semantics(
              label: [reminder.timeLabel, reminder.label].join(' ').trim(),
              child: Switch(
                value: reminder.enabled,
                onChanged: onEnabledChanged,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    reminder.timeLabel,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: reminder.enabled ? colors.text : colors.textMuted,
                    ),
                  ),
                  if (reminder.label.isNotEmpty)
                    Text(
                      reminder.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: reminder.enabled
                            ? colors.text
                            : colors.textMuted,
                      ),
                    ),
                  const SizedBox(height: 2),
                  Text(
                    [daysLabel(reminder), ?reminder.prayer?.title].join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: VavakaText.footnote.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: Copy.deleteReminder,
              onPressed: onDelete,
              icon: Icon(Icons.delete_outline, color: colors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddReminderButton extends StatelessWidget {
  const _AddReminderButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = VavakaColors.of(context);
    return Material(
      color: colors.surfaceRaised,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add, size: 20, color: colors.accent),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  Copy.addReminder,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.accentText,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-screen list of every prayer by category, filtered by title.
class _PrayerPicker extends HookWidget {
  const _PrayerPicker({required this.repository});

  final PrayerRepository repository;

  @override
  Widget build(BuildContext context) {
    final snapshot = useFuture(
      useMemoized(repository.loadCategories, [repository]),
    );
    final query = useState('');
    final colors = VavakaColors.of(context);

    Widget results(List<PrayerCategory> categories) {
      final pattern = searchPattern(query.value.trim());
      // Category names (String) followed by their matching prayers.
      final items = <Object>[
        for (final category in categories)
          if (category.prayers.where(
                (p) => pattern?.hasMatch(p.fullTitle) ?? true,
              )
              case final prayers when prayers.isNotEmpty) ...[
            category.name,
            ...prayers,
          ],
      ];
      if (items.isEmpty) {
        return const EmptyState(
          icon: Icons.search_off,
          message: Copy.noResults,
        );
      }
      return ListView.builder(
        padding: EdgeInsets.only(
          bottom: 16 + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: items.length,
        itemBuilder: (context, index) => switch (items[index]) {
          final String name => Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: SectionLabel(name),
          ),
          final Prayer prayer => ListTile(
            title: Text(
              prayer.fullTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(prayer.author),
            onTap: () => Navigator.of(context).pop(prayer),
          ),
          _ => const SizedBox.shrink(),
        },
      );
    }

    return Dialog.fullscreen(
      child: Scaffold(
        appBar: VavakaAppBar(
          leading: BackAction(onPressed: () => Navigator.of(context).pop()),
          title: const PageTitle(Copy.choosePrayer),
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: TextField(
                  style: VavakaText.callout.copyWith(color: colors.text),
                  decoration: InputDecoration(
                    hintText: Copy.searchPrayers,
                    hintStyle: TextStyle(color: colors.textMuted),
                    prefixIcon: Icon(Icons.search, color: colors.textMuted),
                    filled: true,
                    fillColor: colors.surfaceRaised,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (value) => query.value = value,
                ),
              ),
              Expanded(
                child: switch (snapshot) {
                  AsyncSnapshot(:final error?) => ErrorMessage(error: error),
                  AsyncSnapshot(data: final List<PrayerCategory> categories) =>
                    results(categories),
                  _ => const SizedBox.shrink(),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The time wheel's only strings: hours padded as "06" like the minutes, and
/// Malagasy screen-reader labels (Flutter has none for Malagasy).
class _WheelLocalizations extends DefaultCupertinoLocalizations {
  const _WheelLocalizations();

  static const delegate = _WheelLocalizationsDelegate();

  @override
  String datePickerHour(int hour) => hour.toString().padLeft(2, '0');

  @override
  String datePickerHourSemanticsLabel(int hour) => '$hour ${Copy.hours}';

  @override
  String datePickerMinuteSemanticsLabel(int minute) =>
      '$minute ${Copy.minutes}';
}

class _WheelLocalizationsDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const _WheelLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      SynchronousFuture(const _WheelLocalizations());

  @override
  bool shouldReload(_WheelLocalizationsDelegate old) => false;
}
