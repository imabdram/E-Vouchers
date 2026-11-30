@echo off
setlocal EnableExtensions EnableDelayedExpansion
cd /d "%~dp0"
title E-Vouchers - Flutter APK Builder

echo ======================================================
echo            E-VOUCHERS - FLUTTER APK BUILDER
echo ======================================================
echo.

where flutter >nul 2>nul
if errorlevel 1 (
  echo ERROR: Flutter was not found in PATH.
  echo Add Flutter\bin to Windows PATH, then reopen this window.
  pause
  exit /b 1
)

echo [1/4] Downloading Flutter packages...
call flutter pub get
if errorlevel 1 goto :failed

echo.
echo [2/4] Cleaning old build...
if exist "android\gradlew.bat" (
  pushd android
  call gradlew.bat --stop >nul 2>nul
  popd
)
call flutter clean
if errorlevel 1 goto :failed

call flutter pub get
if errorlevel 1 goto :failed

echo.
echo [3/4] Building OFFLINE release APK...
echo       No login, no server. All data stays on this phone.
call flutter build apk --release --dart-define=OFFLINE=true
if errorlevel 1 goto :failed

if not exist "build\app\outputs\flutter-apk\app-release.apk" (
  echo ERROR: Flutter reported success, but the APK was not found.
  goto :failed
)

echo.
echo [4/4] Copying APK to output...
if not exist "output" mkdir "output"
copy /Y "build\app\outputs\flutter-apk\app-release.apk" "output\E-Vouchers-Offline.apk" >nul

echo.
echo ======================================================
echo BUILD SUCCESSFUL
echo APK: %CD%\output\E-Vouchers-Offline.apk
echo ======================================================
start "" "%CD%\output"
pause
exit /b 0

:failed
echo.
echo ======================================================
echo BUILD FAILED. Read the first error shown above.
echo ======================================================
pause
exit /b 1
