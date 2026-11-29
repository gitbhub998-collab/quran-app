"""Runs inside the CI emulator: drives the real release APK and records evidence in ci-out/."""
import os, re, subprocess, sys, time, urllib.request
import xml.etree.ElementTree as ET

OUT = 'ci-out'
PKG = 'com.belal.quran_app'
os.makedirs(OUT, exist_ok=True)
log = []


def adb(*a, text=True, check=False):
    r = subprocess.run(['adb', *a], capture_output=True, text=text)
    return r.stdout if text else r.stdout


def save(name, data):
    with open(os.path.join(OUT, name), 'w', encoding='utf-8') as f:
        f.write(data)


def shot(name):
    with open(os.path.join(OUT, name), 'wb') as f:
        f.write(subprocess.run(['adb', 'exec-out', 'screencap', '-p'], capture_output=True).stdout)


def ui():
    adb('shell', 'uiautomator', 'dump', '/sdcard/ui.xml')
    return adb('exec-out', 'cat', '/sdcard/ui.xml')


def nodes(xml):
    try:
        root = ET.fromstring(xml)
    except Exception:
        return []
    out = []
    for n in root.iter('node'):
        d = n.get('content-desc') or ''
        m = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', n.get('bounds') or '')
        if d and m:
            x1, y1, x2, y2 = map(int, m.groups())
            out.append((d, n.get('clickable') == 'true', (x1 + x2) // 2, (y1 + y2) // 2))
    return out


def tap(label, exact=False, pick=0, dx=0):
    """Taps the pick-th clickable node whose label contains (or equals) `label`."""
    for _ in range(4):
        xml = ui()
        c = [n for n in nodes(xml) if (n[0] == label if exact else label in n[0])]
        cc = [n for n in c if n[1]] or c
        if len(cc) > pick:
            d, _, x, y = cc[pick]
            adb('shell', 'input', 'tap', str(x + dx), str(y))
            log.append('tap OK: %s' % label)
            return True
        time.sleep(2)
    log.append('tap MISSING: %s | seen: %s' % (label, ' ; '.join(sorted(set(n[0][:30] for n in nodes(ui())))[:40])))
    return False


def our_session():
    t = adb('shell', 'dumpsys', 'media_session')
    i = t.find('media-session %s/' % PKG)
    if i < 0:
        return ''
    j = t.find('\n  ', i + 10)
    # the session block ends at the next session header
    m = re.search(r'\n\s*\S+ [\w.]+/\S+ \(userId=', t[i + 10:])
    return t[i:i + 10 + (m.start() if m else 3000)]


def meta():
    s = our_session()
    m = re.search(r'metadata:.*', s)
    st = re.search(r'state=PlaybackState \{[^}]*\}', s)
    return (m.group(0) if m else 'no metadata'), (st.group(0)[:140] if st else 'no state')


def notif_info():
    t = adb('shell', 'dumpsys', 'notification', '--noredact')
    i = t.find('pkg=%s' % PKG)
    if i < 0:
        return 'NO notification record', ''
    blk = t[i:i + 6000]
    title = re.search(r'android\.title=([^\n]*)', blk)
    actions = re.findall(r'\n\s+\[\d\]\s+(.*)', blk)
    acts = re.search(r'actions=\{(.*?)\}', blk, re.S)
    return 'FOUND', 'title=%s | actions=%s' % (title.group(1)[:80] if title else '?', (acts.group(1) if acts else '').replace('\n', ' ')[:300])


adb('wait-for-device')
save('sdk.txt', adb('shell', 'getprop', 'ro.build.version.sdk'))
apk = 'build/app/outputs/flutter-apk/app-x86_64-release.apk'
save('install.txt', subprocess.run(['adb', 'install', '-r', apk], capture_output=True, text=True).stdout)
adb('shell', 'pm', 'grant', PKG, 'android.permission.POST_NOTIFICATIONS')
adb('shell', 'pm', 'grant', PKG, 'android.permission.ACCESS_FINE_LOCATION')
adb('shell', 'pm', 'grant', PKG, 'android.permission.ACCESS_COARSE_LOCATION')
adb('emu', 'geo', 'fix', '31.2357', '30.0444')
adb('logcat', '-c')
adb('shell', 'monkey', '-p', PKG, '-c', 'android.intent.category.LAUNCHER', '1')
time.sleep(10)
shot('01_home.png')
checks = []

# ---- radio: play, then switch stations both ways
tap('تشغيل')
time.sleep(15)
shot('02_radio_playing.png')
m1 = meta()
checks.append(('radio Cairo playing: media session', m1))
checks.append(('radio Cairo playing: notification', notif_info()))
adb('shell', 'cmd', 'statusbar', 'expand-notifications'); time.sleep(3)
shot('03_shade_cairo.png')
adb('shell', 'cmd', 'statusbar', 'collapse'); time.sleep(1)

tap('من السعودية')
time.sleep(10)
m2 = meta()
checks.append(('after switching to Saudi: media session', m2))
checks.append(('after switching to Saudi: notification', notif_info()))
adb('shell', 'cmd', 'statusbar', 'expand-notifications'); time.sleep(3)
shot('04_shade_saudi.png')
adb('shell', 'cmd', 'statusbar', 'collapse'); time.sleep(1)

tap('من القاهرة')
time.sleep(10)
m3 = meta()
checks.append(('after switching back to Cairo: media session', m3))
checks.append(('after switching back to Cairo: notification', notif_info()))

# ---- reciters
tap('القرّاء', exact=True)
time.sleep(3)
shot('05_reciters_home.png')
tap('حقوق الصور')
time.sleep(2)
shot('05b_photo_credits.png')
adb('shell', 'input', 'keyevent', '4')
time.sleep(2)
tap('السعودية', exact=False)
time.sleep(2)
shot('05c_reciters_saudi.png')
checks.append(('reciters: saudi tab labels', [n[0] for n in nodes(ui()) if n[0].startswith('القارئ') or n[0].startswith('تشغيل')][:12]))
tap('مصر', exact=False)
time.sleep(2)
checks.append(('reciters: egypt tab labels', [n[0] for n in nodes(ui()) if n[0].startswith('القارئ')][:12]))
tap('القارئ عبدالباسط عبدالصمد')
time.sleep(3)
shot('06_reciter_page.png')
tap('سورة البقرة', exact=True)
time.sleep(12)
shot('07_reciter_playing.png')
q1 = meta()
checks.append(('reciters: Al-Baqara started: media session', q1))
checks.append(('reciters: Al-Baqara started: notification', notif_info()))
tap('مشغّل القرآن')
time.sleep(4)
shot('08_now_playing.png')
save('ui_player.xml', ui())
# the full player's buttons are tapped at fixed spots (screen 320x640), since the
# accessibility dump does not list them; every tap is verified in the media session
def tapxy(x, y):
    adb('shell', 'input', 'tap', str(x), str(y))
def st():
    m = meta()
    return '%s | %s' % (m[0][:120], m[1][:110])
checks.append(('player opened: state', [st()]))
tapxy(277, 519); time.sleep(8)
checks.append(('player NEXT tapped: state (title should change)', [st()]))
shot('09_now_playing_next.png')
tapxy(160, 519); time.sleep(3)
checks.append(('player PAUSE tapped: state (should be PAUSED)', [st()]))
shot('09b_paused.png')
tapxy(160, 519); time.sleep(4)
checks.append(('player PLAY tapped: state (should be PLAYING)', [st()]))
tapxy(226, 519); time.sleep(3)
checks.append(('player +10s tapped: state', [st()]))
tapxy(93, 519); time.sleep(3)
checks.append(('player -10s tapped: state', [st()]))
tapxy(43, 519); time.sleep(8)
checks.append(('player PREVIOUS tapped: state (title should change back)', [st()]))
shot('09c_previous.png')
# ---- the added Egyptian reciters: open each from the list and start a surah
def focus():
    return [l.strip()[:150] for l in adb('shell', 'dumpsys', 'window').splitlines() if 'mCurrentFocus' in l][:1]
def back_to_tabs():
    for _i in range(6):
        if any(n[0] == 'القرّاء' for n in nodes(ui())):
            return
        adb('shell', 'input', 'keyevent', '4'); time.sleep(2)
def open_reciter(label, surah, key):
    back_to_tabs()
    tap('القرّاء', exact=True); time.sleep(3)
    tap('مصر', exact=False); time.sleep(2)
    found = False
    for _k in range(6):
        if any(n[0] == 'القارئ ' + label for n in nodes(ui())):
            found = True
            break
        adb('shell', 'input', 'swipe', '160', '430', '160', '130', '300'); time.sleep(1)
    shot('14_list_' + key + '.png')
    checks.append(('reciter in Egypt list: ' + label, [str(found)]))
    if not found:
        return
    tap('القارئ ' + label); time.sleep(3)
    shot('14_page_' + key + '.png')
    tap('ابدأ من'); time.sleep(14)
    shot('14_playing_' + key + '.png')
    checks.append(('reciter plays: ' + label + ' surah ' + surah, [st()]))
open_reciter('كامل يوسف البهتيمي', 'الملك', 'behtimy')
open_reciter('الشحات محمد أنور', 'الكهف', 'shahat')
open_reciter('شعبان الصياد', 'مريم', 'sayyad')

# ---- a user walking through the app: speed, sleep timer, share, radio buttons, prayer toggle
tap('مشغّل القرآن'); time.sleep(3)
shot('15_player_again.png')
tapxy(160, 601); time.sleep(2)
checks.append(('player SPEED pill tapped: state', [st(), str(re.findall(r'speed=[0-9.]+', meta()[1])[:1])]))
shot('15_speed.png')
tapxy(260, 601); time.sleep(2)
shot('15_sleep_timer_sheet.png')
tap('اختبار قصير'); time.sleep(3)
checks.append(('reciter sleep timer started (12 s test): state', [st()]))
time.sleep(18)
checks.append(('reciter sleep timer finished: playback must be stopped/paused', [st()]))
shot('15_sleep_timer_done.png')
tapxy(60, 601); time.sleep(3)
shot('15_share_sheet.png')
checks.append(('player SHARE tapped: window in focus (system share sheet expected)', focus()))
adb('shell', 'input', 'keyevent', '4'); time.sleep(2)
tapxy(275, 57); time.sleep(2)
shot('15_player_closed.png')
back_to_tabs()
tap('الإذاعة', exact=True); time.sleep(3)
shot('16_radio_tab.png')
tap('تشغيل'); time.sleep(12)
checks.append(('sleep timer: radio playing before timer', meta()))
tapxy(53, 483); time.sleep(2)
shot('16_sleep_timer_sheet.png')
tap('اختبار قصير'); time.sleep(3)
shot('16_sleep_timer_running.png')
checks.append(('sleep timer started (12 s test): radio still playing', meta()))
time.sleep(20)
shot('16_sleep_timer_done.png')
checks.append(('sleep timer finished: radio must be stopped', meta()))
checks.append(('sleep timer finished: notification', notif_info()))
tapxy(240, 483); time.sleep(3)
shot('16_radio_share_button.png')
checks.append(('radio SHARE tapped: window in focus (system share sheet expected)', focus()))
adb('shell', 'input', 'keyevent', '4'); time.sleep(2)
back_to_tabs()
tap('القرّاء', exact=True); time.sleep(3)
tap('بحث'); time.sleep(2)
shot('16_reciters_search.png')
back_to_tabs()
tap('الصلاة', exact=True); time.sleep(4)
shot('17_prayer_before_toggle.png')
adb('shell', 'cmd', 'statusbar', 'expand-notifications'); time.sleep(3)
shot('10_shade_quran.png')
adb('shell', 'cmd', 'statusbar', 'collapse'); time.sleep(1)
checks.append(('radio session after reciters took over', meta()))

# ---- prayer times (phone location set to Cairo on the emulator)
for _i in range(5):
    if any(n[0] == 'الصلاة' for n in nodes(ui())):
        break
    adb('shell', 'input', 'keyevent', '4')
    time.sleep(2)
tap('الصلاة', exact=True)
time.sleep(25)
shot('11_prayer_nolocation.png')
# The emulator has no GPS fix: the app asks for a city, so pick Cairo like a user would.
if not any(n[0].startswith('الفجر') for n in nodes(ui())):
    if not any(n[0] == 'القاهرة' for n in nodes(ui())):
        tap('اختر مدينة')
        time.sleep(2)
    tap('القاهرة', exact=True)
    time.sleep(6)
shot('11_prayer.png')
labels = [n[0] for n in nodes(ui())]
prayer_labels = [l for l in labels if re.match(r'^(الفجر|الشروق|الظهر|العصر|المغرب|العشاء|الصلاة القادمة)', l)]
checks.append(('prayer: rows and hero shown', prayer_labels))
checks.append(('prayer: place chip', [l for l in labels if 'القاهرة' in l or 'الموقع' in l or 'حدّد' in l or 'نحتاج' in l]))
alarm = adb('shell', 'dumpsys', 'alarm')
mine = [l.strip()[:170] for l in alarm.splitlines() if PKG in l]
checks.append(('prayer: system alarms registered for the app (lines mentioning it)', ['count=%d' % len(mine)] + mine[:4]))
def alarm_count():
    return len([l for l in adb('shell', 'dumpsys', 'alarm').splitlines() if PKG in l and 'RTC_WAKEUP' in l])
n0 = alarm_count()
tap('تنبيه الفجر'); time.sleep(2)
n1 = alarm_count()
shot('17_prayer_toggle_fajr.png')
checks.append(('prayer Fajr bell labels after tap', [n[0] for n in nodes(ui()) if n[0].startswith('تنبيه')][:6]))
tap('تنبيه الفجر'); time.sleep(2)
checks.append(('prayer Fajr bell labels after second tap', [n[0] for n in nodes(ui()) if n[0].startswith('تنبيه')][:6]))
n2 = alarm_count()
checks.append(('prayer Fajr bell: app RTC_WAKEUP alarm lines before / after first tap / after second tap', [str(n0), str(n1), str(n2)]))
tap('الموقع والإعدادات')
time.sleep(2)
shot('12a_settings_open.png')
shot('12_prayer_settings.png')
for _ in range(4):
    adb('shell', 'input', 'swipe', '160', '520', '160', '120', '300'); time.sleep(1)
shot('12b_sheet_bottom.png')
tap('تجربة التنبيه')
time.sleep(1)
adb('shell', 'input', 'keyevent', 'KEYCODE_HOME')
adb('shell', 'am', 'kill', PKG)
time.sleep(2)
checks.append(('prayer: app process after HOME + kill (empty = closed)', [adb('shell', 'pidof', PKG).strip() or 'closed']))
time.sleep(18)
nt = adb('shell', 'dumpsys', 'notification', '--noredact')
hit = [l.strip()[:200] for l in nt.splitlines() if 'هكذا يصلك تنبيه الصلاة' in l or 'tickerText' in l and 'تجربة' in l]
checks.append(('prayer: test alert posted while app closed', hit[:4] or ['NOT FOUND']))
adb('shell', 'cmd', 'statusbar', 'expand-notifications'); time.sleep(3)
shot('13_shade_prayer_alert.png')
adb('shell', 'cmd', 'statusbar', 'collapse'); time.sleep(1)

save('dumpsys_notification.txt', adb('shell', 'dumpsys', 'notification', '--noredact'))
save('dumpsys_media_session.txt', adb('shell', 'dumpsys', 'media_session'))
save('ui_last.xml', ui())
logcat = adb('logcat', '-d')
save('logcat.txt', logcat)

# ---- audio URLs reachable from the runner
sys.path.insert(0, '.')
urls = []
data = open('lib/reciters/data.dart', encoding='utf-8').read()
for m in re.finditer(r"ReciterData\('([^']+)', '([^']+)', '(\w+)', '([^']+)', '[^']*', \[([^\]]*)\]", data):
    nums = [int(x) for x in m.group(5).split(',') if x.strip()] or list(range(1, 115))
    first, last = nums[0], nums[-1]
    urls.append((m.group(2) + ' %03d' % first, m.group(4) + '%03d.mp3' % first))
    if 'refaat' not in m.group(1) and last != first:
        urls.append((m.group(2) + ' %03d' % last, m.group(4) + '%03d.mp3' % last))
bm = [x for x in re.findall(r"https://archive\.org/download/20240303_20240303_2247/[^']+", data)]
if bm:
    urls.append(('البهتيمي first file', bm[0]))
    urls.append(('البهتيمي last file', bm[-1]))
urlres = []
for name, u in urls:
    try:
        req = urllib.request.Request(u, headers={'Range': 'bytes=0-1'})
        with urllib.request.urlopen(req, timeout=20) as r:
            urlres.append('%s: HTTP %s %s' % (name, r.status, r.headers.get('Content-Type')))
    except Exception as e:
        urlres.append('%s: FAILED %s' % (name, e))

with open(os.path.join(OUT, 'summary.md'), 'w', encoding='utf-8') as f:
    f.write('## Emulator result (Android %s)\n' % open(os.path.join(OUT, 'sdk.txt')).read().strip())
    f.write('install: %s\n\n' % open(os.path.join(OUT, 'install.txt')).read().strip().replace('\n', ' '))
    f.write('### UI steps\n' + '\n'.join('- ' + l for l in log) + '\n\n')
    f.write('### Checks\n')
    for name, v in checks:
        f.write('- %s: %s\n' % (name, ' || '.join(v)))
    f.write('\n### Audio URLs (Surah 1, from the CI runner)\n' + '\n'.join('- ' + u for u in urlres) + '\n')
    f.write('\n### App errors in logcat\n')
    pid = adb('shell', 'pidof', PKG).strip()
    for l in logcat.splitlines():
        if (' %s ' % pid in l and re.search(r' [EF] |FATAL|Exception', l)) and 'max_map_count' not in l:
            f.write(l[:220] + '\n')
print(open(os.path.join(OUT, 'summary.md'), encoding='utf-8').read())
