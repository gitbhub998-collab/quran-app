"""Gradle tweaks applied after `flutter create` in CI and locally:
- native libraries stored compressed inside the APK (smaller download);
- core library desugaring, which the scheduled-notification plugin needs;
- minimum Android version 23, which the background refresh plugin needs."""
import re, sys
p = 'android/app/build.gradle.kts'
s = open(p, encoding='utf-8').read()
n = s
if 'useLegacyPackaging' not in n:
    n = re.sub(r'(\nandroid \{\n)', r'\1    packaging {\n        jniLibs {\n            useLegacyPackaging = true\n        }\n    }\n', n, count=1)
# The background refresh plugin needs Android 6 or newer.
n = n.replace('minSdk = flutter.minSdkVersion', 'minSdk = maxOf(23, flutter.minSdkVersion)')
if 'isCoreLibraryDesugaringEnabled' not in n:
    n = n.replace('compileOptions {\n', 'compileOptions {\n        isCoreLibraryDesugaringEnabled = true\n', 1)
if 'desugar_jdk_libs' not in n:
    n += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
if n == s:
    print('already patched'); sys.exit(0)
if 'useLegacyPackaging' not in n or 'isCoreLibraryDesugaringEnabled' not in n:
    sys.exit('gradle patch failed for ' + p)
open(p, 'w', encoding='utf-8').write(n)
print('patched', p)
