# Quran app (Flutter)

Arabic Quran companion app. Feature 1: live Quran radio (Cairo and Saudi).

The repo holds the app source only. CI (`.github/workflows/build.yml`) generates the
Android project with `flutter create`, applies `android_overlay/` (manifest with the audio
service and permissions, and `MainActivity`), then analyzes, tests and builds release APKs.

Fonts (Noto Sans Arabic, 5 weights) are stored in `fonts_b64/` as gzip+base64 text and decoded by CI into `assets/fonts/`.
