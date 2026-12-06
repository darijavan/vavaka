import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../copy.dart';
import '../data/reminders.dart';
import '../theme.dart';
import '../widgets/empty_state.dart';
import '../widgets/section_label.dart';
import '../widgets/vavaka_app_bar.dart';

/// "Tsiahy" tab: daily prayer reminders, as in the Figma "07 · Reminders"
/// (empty) and "07b · Reminders list" frames.
class RemindersScreen extends HookWidget {
  const RemindersScreen({super.key, required this.reminders});

  final Reminders reminders;

  @override
  Widget build(BuildContext context) {
    final items = useValueListenable(reminders);

    void notifyIfDenied(bool granted) {
      if (!granted && context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text(Copy.permissionDenied)));
      }
    }

    Future<void> edit([Reminder? reminder]) => showDialog<void>(
      context: context,
      builder: (_) => _ReminderEditor(reminders: reminders, reminder: reminder),
    );

    final addButton = _AddReminderButton(onPressed: edit);

    return VavakaScaffold(
      appBar: const VavakaAppBar(),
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
                      onEnabledChanged: (enabled) async => notifyIfDenied(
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

class _ReminderEditor extends HookWidget {
  const _ReminderEditor({required this.reminders, required this.reminder});

  final Reminders reminders;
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
    final saving = useState(false);
    final error = useState<String?>(null);

    Future<void> pickTime() async {
      FocusScope.of(context).unfocus();
      final selected = await showTimePicker(
        context: context,
        initialTime: time.value,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        ),
      );
      if (selected != null && context.mounted) {
        time.value = selected;
        error.value = null;
      }
    }

    Future<void> save() async {
      if (saving.value) return;
      final TimeOfDay(:hour, :minute) = time.value;
      final inUse = reminders.value?.any(
        (r) =>
            r.hour == hour &&
            r.minute == minute &&
            (r.hour != existing?.hour || r.minute != existing?.minute),
      );
      if (inUse == true) {
        error.value = Copy.reminderTimeInUse;
        return;
      }
      saving.value = true;
      error.value = null;
      try {
        final saved = existing == null
            ? await reminders.add(hour, minute, label: label.text)
            : await reminders.edit(
                existing,
                hour: hour,
                minute: minute,
                label: label.text,
              );
        if (!context.mounted) return;
        if (saved) {
          Navigator.of(context).pop();
        } else {
          error.value = existing == null
              ? Copy.permissionDenied
              : Copy.reminderTimeInUse;
        }
      } catch (_) {
        if (context.mounted) error.value = Copy.reminderSaveFailed;
      } finally {
        if (context.mounted) saving.value = false;
      }
    }

    final timeLabel = MaterialLocalizations.of(
      context,
    ).formatTimeOfDay(time.value, alwaysUse24HourFormat: true);
    return AlertDialog(
      title: Text(existing == null ? Copy.addReminder : Copy.editReminder),
      scrollable: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            onPressed: saving.value ? null : pickTime,
            icon: const Icon(Icons.schedule),
            label: Text('${Copy.reminderTime} · $timeLabel'),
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
            Switch(value: reminder.enabled, onChanged: onEnabledChanged),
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
                    Copy.daily,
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
                    color: colors.accent,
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
