import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'api.dart';
import 'push.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'strings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.instance.load();
  await Push.instance.init();
  if (Api.instance.signedIn) Push.instance.register();
  runApp(const TammeniApp());
}

class TammeniApp extends StatefulWidget {
  const TammeniApp({super.key});

  @override
  State<TammeniApp> createState() => _TammeniAppState();
}

class _TammeniAppState extends State<TammeniApp> {
  late bool _signedIn = Api.instance.signedIn;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tammeni',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1D9E75)),
        useMaterial3: true,
      ),
      // Follows the phone's language: Arabic (RTL) or English. Unknown languages fall back to Arabic.
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('ar'), Locale('en')],
      localeResolutionCallback: (locale, supported) {
        if (locale != null && locale.languageCode == 'en') return const Locale('en');
        return const Locale('ar');
      },
      home: _signedIn
          ? HomeScreen(onSignedOut: () => setState(() => _signedIn = false))
          : OnboardingScreen(onDone: () {
              Push.instance.register();
              setState(() => _signedIn = true);
            }),
      builder: (context, child) => child ?? const SizedBox.shrink(),
      onGenerateTitle: (context) => tr(context, 'appName'),
    );
  }
}
