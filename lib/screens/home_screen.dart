import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import '../api.dart';
import '../push.dart';
import '../strings.dart';
import 'circle_form.dart';
import 'circle_screen.dart';

String errorText(BuildContext context, Object e, {String? codeKey}) {
  if (e is ApiException) {
    if (e.status == 0) return tr(context, 'errorNetwork');
    if (e.status == 402) return tr(context, 'errorFull');
    if (e.status == 404 && codeKey != null) return tr(context, codeKey);
  }
  return tr(context, 'errorGeneric');
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onSignedOut});
  final VoidCallback onSignedOut;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Map<String, dynamic>>? _circles;
  String? _error;
  bool _checkingIn = false;
  bool _checkedInNow = false;

  StreamSubscription<RemoteMessage>? _pushSub;

  @override
  void initState() {
    super.initState();
    _load();
    // A push while the app is open: show it and refresh the circles.
    _pushSub = Push.instance.foreground.listen((m) {
      if (!mounted) return;
      final n = m.notification;
      if (n != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text([n.title, n.body].whereType<String>().join(' — '))),
        );
      }
      _load();
    });
  }

  @override
  void dispose() {
    _pushSub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await Api.instance.circles();
      if (!mounted) return;
      setState(() {
        _circles = list;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = errorText(context, e));
    }
  }

  bool get _isChecker => (_circles ?? []).any((c) => c['role'] == 'checker' || c['role'] == 'both');

  Future<void> _checkIn() async {
    final messenger = ScaffoldMessenger.of(context);
    final okText = tr(context, 'checkedInToday');
    setState(() => _checkingIn = true);
    try {
      await Api.instance.checkIn();
      if (!mounted) return;
      setState(() => _checkedInNow = true);
      messenger.showSnackBar(SnackBar(content: Text(okText)));
      // Let the big button return to normal after a while; one tap per day is the point, but a
      // second tap is harmless and re-confirms.
      Timer(const Duration(seconds: 6), () {
        if (mounted) setState(() => _checkedInNow = false);
      });
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(errorText(context, e))));
    } finally {
      if (mounted) setState(() => _checkingIn = false);
    }
  }

  Future<void> _create() async {
    final messenger = ScaffoldMessenger.of(context);
    final res = await showCircleForm(context, creating: true);
    if (res == null || !mounted) return;
    try {
      await Api.instance.createCircle(name: res.value, role: res.role, checkinTime: res.checkinTime);
      await _load();
    } catch (e) {
      if (mounted) messenger.showSnackBar(SnackBar(content: Text(errorText(context, e))));
    }
  }

  Future<void> _join() async {
    final messenger = ScaffoldMessenger.of(context);
    final res = await showCircleForm(context, creating: false);
    if (res == null || !mounted) return;
    try {
      await Api.instance.joinCircle(code: res.value.toUpperCase(), role: res.role, checkinTime: res.checkinTime);
      await _load();
    } catch (e) {
      if (mounted) messenger.showSnackBar(SnackBar(content: Text(errorText(context, e, codeKey: 'errorCode'))));
    }
  }

  void _openAddMenu() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.add_circle_outline),
              title: Text(tr(sheetContext, 'createCircle')),
              onTap: () {
                Navigator.pop(sheetContext);
                _create();
              },
            ),
            ListTile(
              leading: const Icon(Icons.vpn_key_outlined),
              title: Text(tr(sheetContext, 'joinCircle')),
              onTap: () {
                Navigator.pop(sheetContext);
                _join();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(context, 'myCircles')),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await Api.instance.signOut();
              widget.onSignedOut();
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(onPressed: _openAddMenu, child: const Icon(Icons.add)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _body(scheme),
      ),
    );
  }

  Widget _body(ColorScheme scheme) {
    if (_error != null && _circles == null) {
      return ListView(children: [
        const SizedBox(height: 120),
        Center(child: Text(_error!)),
        Center(child: TextButton(onPressed: _load, child: Text(tr(context, 'retry')))),
      ]);
    }
    if (_circles == null) return const Center(child: CircularProgressIndicator());

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_isChecker)
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: SizedBox(
              height: 140,
              child: FilledButton(
                onPressed: _checkingIn ? null : _checkIn,
                style: FilledButton.styleFrom(
                  backgroundColor: _checkedInNow ? scheme.tertiary : scheme.primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                ),
                child: _checkingIn
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(_checkedInNow ? Icons.check_circle : Icons.favorite, size: 48),
                          const SizedBox(height: 8),
                          Text(tr(context, 'iAmOk'),
                              style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.white)),
                        ],
                      ),
              ),
            ),
          ),
        if (_circles!.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 60),
            child: Text(tr(context, 'noCircles'), textAlign: TextAlign.center),
          ),
        for (final c in _circles!)
          Card(
            child: ListTile(
              leading: const Icon(Icons.groups),
              title: Text(c['name'] as String),
              subtitle: Text(tr(
                context,
                c['role'] == 'watcher' ? 'roleWatcher' : c['role'] == 'checker' ? 'roleChecker' : 'roleBoth',
              )),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => CircleScreen(circleId: c['id'] as String)),
                );
                if (mounted) _load();
              },
            ),
          ),
      ],
    );
  }
}
