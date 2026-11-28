"""Stores native libraries compressed inside the APK (smaller download, the system
unpacks them at install). Applied after `flutter create` in CI and locally."""
import re, sys
p = 'android/app/build.gradle.kts'
s = open(p, encoding='utf-8').read()
if 'useLegacyPackaging' in s:
    print('already patched'); sys.exit(0)
n = re.sub(r'(\nandroid \{\n)', r'\1    packaging {\n        jniLibs {\n            useLegacyPackaging = true\n        }\n    }\n', s, count=1)
if n == s:
    sys.exit('android block not found in ' + p)
open(p, 'w', encoding='utf-8').write(n)
print('patched', p)
