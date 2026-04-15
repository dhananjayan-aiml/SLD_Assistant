# Setup and Run Guide

This document explains how to set up, run, and test SLD Assistant locally.

## Project overview

SLD Assistant is a Flutter app for learner screening. It uses local device features such as speech recognition, camera capture, file picking, and optional on-device Gemma 3n model execution.

## Prerequisites

### Required software

- Flutter SDK
- Dart SDK
- Android Studio or Android SDK command-line tools
- JDK 17
- Git

### Recommended versions

- Flutter stable compatible with Dart 3.10.x
- Android compile SDK compatible with the current project configuration
- JDK 17

## Install Flutter

Make sure Flutter is installed and available in your PATH.

Check:

```powershell
flutter --version
dart --version
```

If you prefer using full paths on Windows, the project has previously been run with:

- `C:\flutter\bin\flutter.bat`
- `C:\flutter\bin\cache\dart-sdk\bin\dart.exe`
- `C:\android-sdk\platform-tools\adb.exe`

## Clone or open the project

Open the repository folder:

```powershell
cd D:\personal_projects\college\sathish\SLD\sld_assistant
```

If the folder is not already a git clone, you can still work with it directly as a Flutter project.

## Install dependencies

Run:

```powershell
flutter pub get
```

## Verify the code

Run analyzer:

```powershell
dart analyze lib
```

If you are on Windows and want to use the project-specific toolchain paths:

```powershell
$env:FLUTTER_HOME='C:\flutter'
$env:ANDROID_SDK_ROOT='C:\android-sdk'
$env:ANDROID_HOME='C:\android-sdk'
$env:PATH="$env:FLUTTER_HOME\bin;$env:ANDROID_SDK_ROOT\platform-tools;$env:PATH"
```

## Run on Android

### 1. Connect a device

- Enable Developer Options
- Enable USB debugging
- Connect the phone with a data-capable cable
- Accept the USB debugging authorization prompt

### 2. Confirm device detection

```powershell
adb devices -l
flutter devices
```

### 3. Launch the app

```powershell
flutter run
```

Or target a specific device:

```powershell
flutter run -d <device_id>
```

### 4. Install a debug APK manually

If `flutter run` reports the usual APK output mismatch, you can install the generated APK directly:

```powershell
adb install -r .\android\app\build\outputs\flutter-apk\app-debug.apk
adb shell monkey -p com.example.sld_assistant -c android.intent.category.LAUNCHER 1
```

## Run on Windows

To run the desktop build:

```powershell
flutter run -d windows
```

## Run on Web

The web build is useful for UI preview and fallback behavior, but local Gemma 3n inference is not available in the browser build.

```powershell
flutter run -d chrome
```

## Build APK

Build a debug APK:

```powershell
flutter build apk --debug
```

If Flutter reports that it could not find the APK, check:

```powershell
.\android\app\build\outputs\flutter-apk\app-debug.apk
```

## AI model setup

The app supports local Gemma 3n model loading on supported devices.

Use the in-app model setup screen to:

- pick a model file
- install or reload the model
- confirm when AI is ready

Model loading may take time the first time. If the model is not available, the app falls back to structured screening logic.

## Assets used by the app

The project expects these assets to exist:

- `assets/images/bannari_amman_logo.jfif`
- `assets/images/app_icon_source.jfif`

## Common issues

### Device not visible

- Reconnect the cable
- Enable USB debugging
- Accept the authorization prompt
- Use a cable that supports data transfer

### Model loading is slow

- The first load can take a while
- If the setup screen stays on loading too long, reload the model file
- On web, the local model path is not supported

### APK build completes but Flutter says no APK was found

This has happened in this project before. If that occurs, install the APK directly from:

`android/app/build/outputs/flutter-apk/app-debug.apk`

## Verification checklist

Before handing the app off, confirm:

- `dart analyze lib` passes
- the app opens on a physical Android device
- learner profiles can be created
- screening modules open correctly
- report screen shows summary and recommendation sections
- PDF export works

