import 'package:flutter/material.dart';

import '../strings.dart';

/// Result of the create/join dialogs.
class CircleFormResult {
  CircleFormResult({required this.value, required this.role, required this.checkinTime});
  final String value; // circle name (create) or invite code (join)
  final String role; // watcher | checker | both
  final String checkinTime; // HH:mm
}

String formatTime(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

TimeOfDay parseTime(String hhmm) {
  final parts = hhmm.split(':');
  return TimeOfDay(hour: int.tryParse(parts[0]) ?? 10, minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0);
}

/// Shared dialog for "create a circle" and "join with an invite".
Future<CircleFormResult?> showCircleForm(BuildContext context, {required bool creating}) {
  return showDialog<CircleFormResult>(
    context: context,
    builder: (_) => _CircleFormDialog(creating: creating),
  );
}

class _CircleFormDialog extends StatefulWidget {
  const _CircleFormDialog({required this.creating});
  final bool creating;

  @override
  State<_CircleFormDialog> createState() => _CircleFormDialogState();
}

class _CircleFormDialogState extends State<_CircleFormDialog> {
  final _text = TextEditingController();
  // A person creating a circle is usually the worried one; a person joining is usually the one checked on.
  late String _role = widget.creating ? 'watcher' : 'checker';
  TimeOfDay _time = const TimeOfDay(hour: 10, minute: 0);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _needsTime => _role != 'watcher';

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(tr(context, widget.creating ? 'createCircle' : 'joinCircle')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _text,
              autofocus: true,
              textCapitalization: widget.creating ? TextCapitalization.words : TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: tr(context, widget.creating ? 'circleName' : 'inviteCode'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            Text(tr(context, 'whoAmI'), style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final r in const ['watcher', 'checker', 'both'])
                  ChoiceChip(
                    label: Text(tr(context, r == 'watcher' ? 'roleWatcher' : r == 'checker' ? 'roleChecker' : 'roleBoth')),
                    selected: _role == r,
                    onSelected: (_) => setState(() => _role = r),
                  ),
              ],
            ),
            if (_needsTime)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule),
                title: Text(tr(context, 'dailyTime')),
                trailing: Text(_time.format(context), style: Theme.of(context).textTheme.titleMedium),
                onTap: () async {
                  final picked = await showTimePicker(context: context, initialTime: _time);
                  if (picked != null) setState(() => _time = picked);
                },
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr(context, 'cancel'))),
        FilledButton(
          onPressed: () {
            final v = _text.text.trim();
            if (v.isEmpty) return;
            Navigator.pop(
              context,
              CircleFormResult(value: v, role: _role, checkinTime: formatTime(_time)),
            );
          },
          child: Text(tr(context, widget.creating ? 'create' : 'join')),
        ),
      ],
    );
  }
}
