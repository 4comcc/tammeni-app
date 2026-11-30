import 'package:flutter/material.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

import '../api.dart';
import '../strings.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _name = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = tr(context, 'nameRequired'));
      return;
    }
    final lang = langOf(context);
    final genericError = tr(context, 'errorGeneric');
    final networkError = tr(context, 'errorNetwork');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      String tz;
      try {
        tz = await FlutterTimezone.getLocalTimezone();
      } catch (_) {
        tz = 'UTC';
      }
      await Api.instance.register(name: name, locale: lang, timezone: tz);
      if (!mounted) return;
      widget.onDone();
    } on ApiException catch (e) {
      setState(() => _error = e.status == 0 ? networkError : genericError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.favorite, size: 72, color: scheme.primary),
                  const SizedBox(height: 16),
                  Text(
                    tr(context, 'appName'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tr(context, 'tagline'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 32),
                  TextField(
                    controller: _name,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _busy ? null : _start(),
                    decoration: InputDecoration(
                      labelText: tr(context, 'yourName'),
                      border: const OutlineInputBorder(),
                      errorText: _error,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : _start,
                    style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                    child: _busy
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(tr(context, 'start')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
