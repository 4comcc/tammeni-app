import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:share_plus/share_plus.dart';

import '../api.dart';
import '../strings.dart';
import 'circle_form.dart';
import 'home_screen.dart' show errorText;

class CircleScreen extends StatefulWidget {
  const CircleScreen({super.key, required this.circleId});
  final String circleId;

  @override
  State<CircleScreen> createState() => _CircleScreenState();
}

class _CircleScreenState extends State<CircleScreen> {
  Map<String, dynamic>? _data;
  String? _error;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _load();
    // Keep the status fresh while the screen is open.
    _poll = Timer.periodic(const Duration(seconds: 60), (_) => _load());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await Api.instance.circle(widget.circleId);
      if (!mounted) return;
      setState(() {
        _data = d;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = errorText(context, e));
    }
  }

  List<Map<String, dynamic>> get _members => ((_data?['members'] as List?) ?? []).cast<Map<String, dynamic>>();
  List<Map<String, dynamic>> get _alerts => ((_data?['openAlerts'] as List?) ?? []).cast<Map<String, dynamic>>();

  Map<String, dynamic>? get _me {
    for (final m in _members) {
      if (m['id'] == Api.instance.userId) return m;
    }
    return null;
  }

  String _nameOf(String id) {
    for (final m in _members) {
      if (m['id'] == id) return m['name'] as String;
    }
    return '';
  }

  bool get _iAmWatcher => _me?['role'] == 'watcher' || _me?['role'] == 'both';

  Future<void> _claim(String alertId) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await Api.instance.claimAlert(alertId);
    } catch (e) {
      // 409 = someone else just took it; reloading shows who.
      if (e is ApiException && e.status != 409 && mounted) {
        messenger.showSnackBar(SnackBar(content: Text(errorText(context, e))));
      }
    }
    await _load();
  }

  Future<void> _openSettings() async {
    final me = _me;
    if (me == null) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final isChecker = me['role'] == 'checker' || me['role'] == 'both';
    final paused = me['paused'] == true;

    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(tr(sheetContext, 'settings'), style: Theme.of(sheetContext).textTheme.titleMedium)),
            if (isChecker)
              ListTile(
                leading: const Icon(Icons.schedule),
                title: Text(tr(sheetContext, 'dailyTime')),
                trailing: Text(me['checkinTime'] as String),
                onTap: () async {
                  final picked = await showTimePicker(
                    context: sheetContext,
                    initialTime: parseTime(me['checkinTime'] as String),
                  );
                  if (picked == null) return;
                  try {
                    await Api.instance.updateMyMembership(widget.circleId, checkinTime: formatTime(picked));
                  } catch (e) {
                    if (mounted) messenger.showSnackBar(SnackBar(content: Text(errorText(context, e))));
                  }
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                  _load();
                },
              ),
            if (isChecker)
              ListTile(
                leading: Icon(paused ? Icons.play_circle_outline : Icons.beach_access_outlined),
                title: Text(tr(sheetContext, paused ? 'vacationOff' : 'vacation')),
                onTap: () async {
                  try {
                    await Api.instance.updateMyMembership(
                      widget.circleId,
                      pausedUntil: paused ? null : DateTime.now().toUtc().add(const Duration(days: 7)).toIso8601String(),
                    );
                  } catch (e) {
                    if (mounted) messenger.showSnackBar(SnackBar(content: Text(errorText(context, e))));
                  }
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                  _load();
                },
              ),
            ListTile(
              leading: Icon(Icons.exit_to_app, color: Theme.of(sheetContext).colorScheme.error),
              title: Text(tr(sheetContext, 'leave'), style: TextStyle(color: Theme.of(sheetContext).colorScheme.error)),
              onTap: () async {
                final confirmed = await showDialog<bool>(
                  context: sheetContext,
                  builder: (d) => AlertDialog(
                    content: Text(tr(d, 'leaveConfirm')),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr(d, 'cancel'))),
                      FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(tr(d, 'leave'))),
                    ],
                  ),
                );
                if (confirmed != true) return;
                try {
                  await Api.instance.leaveCircle(widget.circleId);
                } catch (e) {
                  if (mounted) messenger.showSnackBar(SnackBar(content: Text(errorText(context, e))));
                  return;
                }
                if (sheetContext.mounted) Navigator.pop(sheetContext);
                navigator.pop(); // back to the circles list
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      appBar: AppBar(
        title: Text(data?['name'] as String? ?? ''),
        actions: [
          if (data != null) IconButton(icon: const Icon(Icons.settings_outlined), onPressed: _openSettings),
        ],
      ),
      body: RefreshIndicator(onRefresh: _load, child: _content()),
    );
  }

  Widget _content() {
    final data = _data;
    if (data == null) {
      if (_error != null) {
        return ListView(children: [
          const SizedBox(height: 120),
          Center(child: Text(_error!)),
          Center(child: TextButton(onPressed: _load, child: Text(tr(context, 'retry')))),
        ]);
      }
      return const Center(child: CircularProgressIndicator());
    }

    final code = data['inviteCode'] as String;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_iAmWatcher)
          for (final a in _alerts) _alertCard(a),
        Text(tr(context, 'members'), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final m in _members) _memberTile(m),
        const SizedBox(height: 24),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr(context, 'inviteCode'), style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 4),
                SelectableText(
                  code,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.ltr,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(letterSpacing: 4, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.copy),
                        label: Text(tr(context, 'copyCode')),
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          final copied = tr(context, 'copied');
                          await Clipboard.setData(ClipboardData(text: code));
                          messenger.showSnackBar(SnackBar(content: Text(copied)));
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        icon: const Icon(Icons.share),
                        label: Text(tr(context, 'shareInvite')),
                        onPressed: () => Share.share('${tr(context, 'inviteMessage')}$code'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _alertCard(Map<String, dynamic> a) {
    final scheme = Theme.of(context).colorScheme;
    final name = _nameOf(a['checkerId'] as String);
    final claimedBy = a['claimedBy'] as String?;
    // Reads "<name> لم يطمئنّ اليوم…" / "<name> hasn't checked in today…" in both languages.
    final line = '$name ${tr(context, 'alertBody')}';
    return Card(
      color: scheme.errorContainer,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.warning_amber_rounded, color: scheme.onErrorContainer),
              const SizedBox(width: 8),
              Text(tr(context, 'alertTitle'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(color: scheme.onErrorContainer)),
            ]),
            const SizedBox(height: 8),
            Text(line, style: TextStyle(color: scheme.onErrorContainer)),
            const SizedBox(height: 12),
            if (claimedBy == null)
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError),
                onPressed: () => _claim(a['id'] as String),
                child: Text(tr(context, 'imOnIt')),
              )
            else
              Text(
                '${tr(context, 'handledBy')} ${claimedBy == Api.instance.userId ? tr(context, 'you') : _nameOf(claimedBy)}',
                style: TextStyle(color: scheme.onErrorContainer, fontWeight: FontWeight.bold),
              ),
          ],
        ),
      ),
    );
  }

  Widget _memberTile(Map<String, dynamic> m) {
    final scheme = Theme.of(context).colorScheme;
    final state = m['state'] as String?; // ok | late | paused | null (pure watcher)
    final isMe = m['id'] == Api.instance.userId;

    Color chipColor;
    String chipText;
    switch (state) {
      case 'ok':
        chipColor = Colors.green.shade100;
        chipText = tr(context, 'stateOk');
      case 'late':
        chipColor = scheme.errorContainer;
        chipText = tr(context, 'stateLate');
      case 'paused':
        chipColor = Colors.grey.shade300;
        chipText = tr(context, 'statePaused');
      default:
        chipColor = Colors.transparent;
        chipText = '';
    }

    String subtitle = tr(
      context,
      m['role'] == 'watcher' ? 'roleWatcher' : m['role'] == 'checker' ? 'roleChecker' : 'roleBoth',
    );
    if (state != null) {
      final last = m['lastCheckinAt'] as String?;
      final lastText = last == null
          ? tr(context, 'never')
          : DateFormat('d MMM HH:mm', langOf(context)).format(DateTime.parse(last).toLocal());
      subtitle = '$subtitle · ${tr(context, 'lastSeen')}: $lastText';
    }

    return Card(
      child: ListTile(
        leading: CircleAvatar(child: Text((m['name'] as String).substring(0, 1).toUpperCase())),
        title: Text(isMe ? '${m['name']} (${tr(context, 'you')})' : m['name'] as String),
        subtitle: Text(subtitle),
        trailing: state == null
            ? null
            : Chip(label: Text(chipText), backgroundColor: chipColor, side: BorderSide.none),
      ),
    );
  }
}
