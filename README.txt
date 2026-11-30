E-VOUCHERS - OFFLINE FLUTTER VERSION

This app is fully offline. There is no login, no server and no account.
Everything (SMS reading, statement import, reports) stays on the phone.

Fastest method:
1. Extract this ZIP to a normal folder, for example Desktop\E-Vouchers.
2. Double-click BUILD_APK.bat.
3. The finished APK is copied to:
   output\E-Vouchers-Offline.apk

Manual CLI method (offline):
  flutter pub get
  flutter build apk --release --dart-define=OFFLINE=true

Online build (login + sync), if ever needed:
  flutter build apk --release --dart-define=API_BASE_URL=https://your-api

Original Flutter output:
  build\app\outputs\flutter-apk\app-release.apk

Important:
- Flutter must be available in Windows PATH.
- Android SDK must be accepted/configured. Check using: flutter doctor
- The app asks for READ_SMS (913 vouchers) and uses the Android document
  picker for .xls statement import and the share sheet for Excel.
- Package: com.evouchers.app. Installing it over the online E-Vouchers build
  replaces that app but keeps the phone database.
- No Customers tab. Received e-vouchers are shown as "You".

Tabs: Home, Daily, Monthly, History, Settings.
Settings: SMS access, Import operator statement, counting rules, about.
