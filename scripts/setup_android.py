#!/usr/bin/env python3
"""Run once after `flutter create . --project-name tammeni --org com.egyptweb`.
Copies google-services.json and wires the Google Services Gradle plugin (Groovy or Kotlin DSL)."""
import pathlib, re, shutil, sys

root = pathlib.Path(__file__).resolve().parent.parent
android = root / "android"
if not android.exists():
    sys.exit("android/ not found - run `flutter create .` first")

shutil.copy(root / "firebase" / "google-services.json", android / "app" / "google-services.json")

PLUGIN_VER = "4.4.2"

def patch(path, fn):
    s = path.read_text()
    n = fn(s)
    if n != s:
        path.write_text(n)
        print("patched", path.relative_to(root))

# Plugin declaration (new Flutter template: settings.gradle[.kts]; older: android/build.gradle[.kts]).
for name in ("settings.gradle.kts", "settings.gradle"):
    p = android / name
    if p.exists() and "com.google.gms.google-services" not in p.read_text():
        kts = name.endswith(".kts")
        line = (f'    id("com.google.gms.google-services") version "{PLUGIN_VER}" apply false\n'
                if kts else f'    id "com.google.gms.google-services" version "{PLUGIN_VER}" apply false\n')
        patch(p, lambda s: re.sub(r"(plugins\s*\{\n)(?=(?:.|\n)*?id\(?\"?dev\.flutter\.flutter-plugin-loader)",
                                  r"\1" + line.replace("\\", "\\\\"), s, count=1)
              if "dev.flutter.flutter-plugin-loader" in s else s)
        break

# Apply in the app module.
for name in ("build.gradle.kts", "build.gradle"):
    p = android / "app" / name
    if p.exists() and "com.google.gms.google-services" not in p.read_text():
        kts = name.endswith(".kts")
        line = ('    id("com.google.gms.google-services")\n' if kts else '    id "com.google.gms.google-services"\n')
        patch(p, lambda s: re.sub(r"(plugins\s*\{\n)", r"\1" + line, s, count=1))
        # firebase_messaging needs minSdk >= 21 (Flutter default is already >= 21; leave as is).
        break

print("done. Verify with: grep -R google-services android --include=*.gradle*")
