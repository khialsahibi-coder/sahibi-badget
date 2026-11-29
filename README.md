# Sahibi Budget (Flutter)

Flutter rebuild of the Sahibi Budget Android app (originally Kivy/KivyMD).

## Setup
```bash
flutter create --org com.sahibi --project-name sahibi_budget .   # generates android/ ios/ (keeps lib/ and pubspec.yaml)
flutter pub get
dart run flutter_launcher_icons                                  # applies assets/icon/icon.png as the app icon
flutter run
flutter build apk --release
```
If `flutter create` overwrites `pubspec.yaml` or `lib/main.dart`, restore them from this folder.

Then set the display name in `android/app/src/main/AndroidManifest.xml`: `android:label="Sahibi Budget"`.

Dates are shown in the Solar Hijri (Shamsi/Jalali) calendar (`lib/shamsi.dart`); entries are stored with Gregorian ISO timestamps.

Data is saved to `budget_data.json` (same format as the original app).
