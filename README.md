# Tammeni (طمّني) — Flutter app

Client for `../tammeni-api`. Arabic (RTL) and English, follows the phone language.

## First run
```bash
cd tammeni-app
flutter create . --project-name tammeni --org com.egyptweb   # generates android/ ios/ (keeps lib/ and pubspec.yaml)
flutter pub get
flutter analyze
flutter run --dart-define=API_URL=https://YOUR-API.vercel.app
```
Android emulator default API is `http://10.0.2.2:3000` (your machine's localhost). On a real phone use your deployed URL
(plain `http://` also needs `android:usesCleartextTraffic="true"` in AndroidManifest for debug).

## What's here
- Onboarding (name → anonymous device account, timezone detected automatically)
- Home: big "I'm OK" button (if you are a checker in any circle), list of circles, create / join by invite code
- Circle: member status (OK / not checked in / vacation), open alerts with "I'm on it", invite code copy + share,
  settings (daily time, 7-day vacation mode, leave)

## Not done yet
- Push notifications (needs Firebase: `firebase_messaging` + sending side in the API). Until then reminders/alerts
  only arrive when the app is opened and pulled to refresh (auto-refresh every 60 s while a circle is open).
- Lock-screen/notification "I'm OK" action, home-screen widget, watch app.
- Subscriptions (RevenueCat) and WhatsApp/SMS channels.
- This code was written without a Flutter SDK available, so it has NOT been compiled yet — run `flutter analyze` first
  and send me any errors.
