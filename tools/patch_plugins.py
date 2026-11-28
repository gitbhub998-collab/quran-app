"""Patches just_audio_background in the pub cache (run after `flutter pub get`).

1. The plugin always adds a Stop button to the media notification. The app wants
   play/pause (and skip when there is a queue) only.
2. The plugin only refreshes the notification's media item when the track index
   or duration changes, so loading another single-item source (switching radio
   stations) leaves the old title. Push the new item on every load.
Fails loudly when the plugin source no longer matches, so a silent no-op cannot
ship."""
import glob
import os
import sys

root = os.environ.get('PUB_CACHE') or os.path.expanduser('~/.pub-cache')
files = glob.glob(os.path.join(root, 'hosted', 'pub.dev', 'just_audio_background-*', 'lib', 'just_audio_background.dart'))
if not files:
    sys.exit('just_audio_background not found in ' + root)
for f in files:
    s = open(f, encoding='utf-8').read()
    if 'WASTAQIM_PATCHED' in s:
        print('already patched', f)
        continue
    a = "      MediaControl.stop,\n"
    b = "    _updateQueue();\n    final response = await (await _player).load(LoadRequest("
    if a not in s or b not in s:
        sys.exit('plugin source changed, patch does not apply: ' + f)
    s = s.replace(a, "", 1)
    s = s.replace(
        b,
        "    _updateQueue();\n"
        "    // WASTAQIM_PATCHED\n"
        "    final startIndex = request.initialIndex ?? 0;\n"
        "    if (startIndex >= 0 && startIndex < sequence.length) {\n"
        "      index = startIndex;\n"
        "      mediaItem.add(sequence[startIndex].tag as MediaItem);\n"
        "    }\n"
        "    final response = await (await _player).load(LoadRequest(",
        1,
    )
    open(f, 'w', encoding='utf-8').write(s)
    print('patched', f)
