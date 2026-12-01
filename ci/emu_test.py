"""Runs inside the CI emulator: drives the real release APK and records evidence in ci-out/."""
import os, re, subprocess, sys, time, urllib.request
import xml.etree.ElementTree as ET

OUT = 'ci-out'
PKG = 'com.belal.quran_app'
os.makedirs(OUT, exist_ok=True)
log = []


T0 = time.time()
DEADLINE = T0 + 34 * 60


def adb(*a, text=True, check=False):
    try:
        r = subprocess.run(['adb', *a], capture_output=True, text=text, timeout=90)
    except subprocess.TimeoutExpired:
        return ''
    return r.stdout or ''


def save(name, data):
    with open(os.path.join(OUT, name), 'w', encoding='utf-8') as f:
        f.write(data)


def shot(name):
    with open(os.path.join(OUT, name), 'wb') as f:
        f.write(subprocess.run(['adb', 'exec-out', 'screencap', '-p'], capture_output=True, timeout=60).stdout)


def ui():
    if time.time() > DEADLINE:
        raise RuntimeError('emulator test deadline reached')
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
OLDAPK = '/tmp/keep/old-x86_64.apk'
upd = []
if os.path.exists(OLDAPK):
    r0 = subprocess.run(['adb', 'install', OLDAPK], capture_output=True, text=True).stdout.strip()
    def ver():
        d = adb('shell', 'dumpsys', 'package', PKG)
        return '%s %s' % (' '.join(re.findall(r'versionName=\S+', d)[:1]), ' '.join(re.findall(r'versionCode=\d+', d)[:1]))
    upd.append('old install: %s | %s' % (r0, ver()))
    adb('shell', 'pm', 'grant', PKG, 'android.permission.POST_NOTIFICATIONS')
    adb('shell', 'monkey', '-p', PKG, '-c', 'android.intent.category.LAUNCHER', '1')
    time.sleep(8)
    shot('00_old_version_running.png')
    r1 = subprocess.run(['adb', 'install', '-r', apk], capture_output=True, text=True)
    upd.append('update install (adb install -r over old): %s %s' % (r1.stdout.strip(), r1.stderr.strip()[:200]))
    upd.append('after update: %s' % ver())
    sig = adb('shell', 'dumpsys', 'package', PKG)
    save('update_dumpsys.txt', sig)
save('install.txt', 'UPDATE-OVER TEST: ' + ' || '.join(upd) + '\n' + subprocess.run(['adb', 'install', '-r', apk], capture_output=True, text=True).stdout)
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
checks.append(('reciters: no photo credits button (removed on purpose)', [str(not any(n[0] == 'حقوق الصور' for n in nodes(ui())))]))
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

def open_settings_tab():
    back_to_tabs()
    tap('الإعدادات', exact=True)
    time.sleep(3)
    for _i in range(8):
        adb('shell', 'input', 'swipe', '160', '160', '160', '560', '200')
    time.sleep(1)

def tap_row_switch(label):
    """Taps the switch at the left end (RTL trailing side) of the Settings row titled `label`."""
    for _i in range(14):
        try:
            root = ET.fromstring(ui())
        except Exception:
            root = None
        if root is not None:
            for n in root.iter('node'):
                m = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', n.get('bounds') or '')
                if m and (n.get('content-desc') or '') == label:
                    x1, y1, x2, y2 = map(int, m.groups())
                    adb('shell', 'input', 'tap', str(x1 + 45), str((y1 + y2) // 2))
                    log.append('tap_row_switch OK: ' + label)
                    return True
        adb('shell', 'input', 'swipe', '160', '520', '160', '200', '300')
        time.sleep(1)
    log.append('tap_row_switch MISSING: ' + label)
    return False

def tap_scroll(label, exact=False, tries=14):
    for _i in range(tries):
        if any((n[0] == label if exact else label in n[0]) for n in nodes(ui())):
            return tap(label, exact=exact)
        adb('shell', 'input', 'swipe', '160', '520', '160', '160', '300')
        time.sleep(1)
    log.append('tap_scroll MISSING: ' + label)
    return False

def to_top():
    for _i in range(10):
        adb('shell', 'input', 'swipe', '160', '160', '160', '560', '250')
    time.sleep(1)

adb('shell', 'input', 'keyevent', 'KEYCODE_WAKEUP')
adb('shell', 'am', 'force-stop', PKG)
adb('shell', 'monkey', '-p', PKG, '-c', 'android.intent.category.LAUNCHER', '1')
time.sleep(8)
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
    if not tap('القاهرة', exact=True):
        open_settings_tab()
        if tap_scroll('المدينة', exact=True):
            time.sleep(2)
            tap('القاهرة', exact=True)
            time.sleep(4)
        back_to_tabs()
        tap('الصلاة', exact=True)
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
open_settings_tab()
shot('12a_settings_open.png')
shot('12_settings_top.png')
tap_scroll('جرّب تنبيه الصلاة')
shot('12b_settings_prayer.png')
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


# ================= reminders, water, settings, radio layout (new) =================
def rects():
    xml = ui()
    out = {}
    try:
        root = ET.fromstring(xml)
    except Exception:
        return out
    for n in root.iter('node'):
        d = (n.get('content-desc') or '') or (n.get('text') or '')
        m = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', n.get('bounds') or '')
        if d and m and d not in out:
            out[d] = tuple(map(int, m.groups()))
    return out

def tap_any(label, exact=False):
    """Taps a node by its text or description (also works inside the notification shade)."""
    xml = ui()
    try:
        root = ET.fromstring(xml)
    except Exception:
        return False
    for n in root.iter('node'):
        d = (n.get('content-desc') or '') or (n.get('text') or '')
        m = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', n.get('bounds') or '')
        if m and ((d == label) if exact else (label in d)):
            x1, y1, x2, y2 = map(int, m.groups())
            adb('shell', 'input', 'tap', str((x1 + x2) // 2), str((y1 + y2) // 2))
            log.append('tap_any OK: ' + label)
            return True
    log.append('tap_any MISSING: ' + label)
    return False

def posted():
    """Titles of the notifications currently posted by the app."""
    t = adb('shell', 'dumpsys', 'notification', '--noredact')
    out = []
    for blk in t.split('NotificationRecord')[1:]:
        if 'pkg=%s' % PKG not in blk[:400]:
            continue
        ti = re.search(r'android\.title=([^\n]*)', blk)
        tx = re.search(r'android\.text=([^\n]*)', blk)
        idm = re.search(r'id=(\d+)', blk[:300])
        out.append(((idm.group(1) if idm else '?'), ti.group(1).strip() if ti else '?', tx.group(1).strip()[:70] if tx else ''))
    return out

def relaunch():
    adb('shell', 'am', 'force-stop', PKG)
    adb('shell', 'monkey', '-p', PKG, '-c', 'android.intent.category.LAUNCHER', '1')
    time.sleep(8)

def open_reminders():
    back_to_tabs()
    tap('اليوم', exact=True)
    time.sleep(3)

def swipe_up():
    adb('shell', 'input', 'swipe', '160', '480', '160', '160', '300')
    time.sleep(1)

SW = int((re.findall(r'(\d+)x\d+', adb('shell', 'wm', 'size')) or ['320'])[-1])
try:
    # -- radio layout: same place with and without the Quran mini player
    relaunch()
    tap('القرّاء', exact=True); time.sleep(3)
    tap('مصر', exact=False); time.sleep(2)
    tap('تشغيل الحصري', exact=True); time.sleep(8)
    shot('21_after_play_tap.png')
    back_to_tabs()
    tap('الإذاعة', exact=True); time.sleep(3)
    r_with = rects()
    shot('21_radio_with_miniplayer.png')
    checks.append(('radio WITH mini player: share / timer / screen width',
                   [str(r_with.get('مشاركة')), str(r_with.get('مؤقت الإيقاف')), 'width=%d' % SW]))
    if r_with.get('مشاركة') and r_with.get('مؤقت الإيقاف'):
        a, b = r_with['مشاركة'], r_with['مؤقت الإيقاف']
        mid = ((a[0] + a[2]) / 2 + (b[0] + b[2]) / 2) / 2
        checks.append(('radio controls centred (share+timer midpoint vs screen centre, px)', ['%.0f vs %.0f' % (mid, SW / 2)]))
    # kill the app: with no player the mini player is gone; radio must keep the same place
    relaunch()
    tap('الإذاعة', exact=True); time.sleep(3)
    r_without = rects()
    shot('21_radio_without_miniplayer.png')
    checks.append(('radio WITHOUT mini player: share / timer', [str(r_without.get('مشاركة')), str(r_without.get('مؤقت الإيقاف'))]))
    checks.append(('radio buttons did not move between the two states', [str(r_with.get('مشاركة') == r_without.get('مشاركة') and r_with.get('مؤقت الإيقاف') == r_without.get('مؤقت الإيقاف'))]))

    # -- reminders screen
    open_reminders()
    shot('20_today_top.png')
    checks.append(('today tab: prayer card + verse labels', [n[0] for n in nodes(ui()) if 'الصلاة القادمة' in n[0] or 'آية اليوم' in n[0] or 'هـ' in n[0]][:6]))
    labs = [n[0] for n in nodes(ui())]
    checks.append(('reminders tab labels', [l for l in labs][:30]))
    swipe_up(); shot('20_reminders_mid.png'); swipe_up(); shot('20_reminders_bottom.png')
    for _i in range(3):
        adb('shell', 'input', 'swipe', '160', '160', '160', '520', '300')
    time.sleep(1)
    # ---- Settings tab: interval, quiet hours (the CI clock is in the quiet window)
    open_settings_tab()
    shot('20s_settings_top.png')
    for _i in range(3):
        swipe_up()
        shot('20s_settings_%d.png' % (_i + 1))
    to_top()
    checks.append(('settings tab: labels (top)', [n[0] for n in nodes(ui())][:30]))
    tap_scroll('ساعة', exact=True); time.sleep(1)
    tap_scroll('زيادة المدة'); time.sleep(1)
    checks.append(('interval + step: value', [n[0] for n in nodes(ui()) if 'دقيقة' in n[0]][:4]))
    tap('إنقاص المدة'); time.sleep(1); tap('إنقاص المدة'); time.sleep(1)
    checks.append(('interval - - steps: value', [n[0] for n in nodes(ui()) if 'دقيقة' in n[0]][:4]))
    shot('22_interval_steps.png')
    tap_scroll('ساعات الهدوء', exact=True); time.sleep(1)
    tap_scroll('من', exact=True); time.sleep(2)
    shot('22_quiet_dialog.png')
    tap('زيادة الدقائق'); time.sleep(1)
    checks.append(('quiet start dialog after + step', [n[0] for n in nodes(ui()) if ':' in n[0] or '٠' in n[0]][:6]))
    tap('تم', exact=True); time.sleep(1)
    shot('22_quiet_set.png')
    to_top()
    tap_scroll('اختبار', exact=False); time.sleep(1)
    time.sleep(30)
    al = [l.strip()[:150] for l in adb('shell', 'dumpsys', 'alarm').splitlines() if PKG in l and 'RTC_WAKEUP' in l]
    checks.append(('rotation scheduled: app RTC_WAKEUP alarm lines', ['count=%d' % len(al)] + al[:2]))
    adb('shell', 'input', 'keyevent', 'KEYCODE_HOME')
    adb('shell', 'am', 'kill', PKG); time.sleep(1)
    checks.append(('app closed before the rotation fires', [adb('shell', 'pidof', PKG).strip() or 'closed']))
    seen = []
    for _i in range(16):
        time.sleep(5)
        for it in posted():
            if it not in seen:
                seen.append(it)
    checks.append(('rotation posted while app closed (id, title, text), first seen order', ['%s | %s | %s' % x for x in seen]))
    titles = []
    for it in seen:
        if it[1] in ('آية اليوم', 'ذكر', 'دعاء') and (not titles or titles[-1] != it[1]):
            titles.append(it[1])
    checks.append(('rotation order seen (should repeat verse, dhikr, dua)', [' > '.join(titles)]))
    adb('shell', 'cmd', 'statusbar', 'expand-notifications'); time.sleep(3)
    shot('23_shade_rotation.png')
    adb('shell', 'cmd', 'statusbar', 'collapse'); time.sleep(1)
    relaunch(); open_settings_tab()
    checks.append(('settings kept after the app was killed: interval text', [n[0] for n in nodes(ui()) if 'ثانية' in n[0] or 'دقيقة' in n[0]][:4]))
    tap_scroll('ساعة', exact=True); time.sleep(1)
    tap_scroll('إنقاص الهدف'); time.sleep(0.5)
    shot('24_water_card.png')
    for _i in range(5):
        tap('إنقاص الهدف'); time.sleep(0.5)
    checks.append(('water goal after 6 minus taps (Settings)', [n[0] for n in nodes(ui()) if 'كوب' in n[0] or 'أكواب' in n[0]][:4]))
    open_reminders()
    tap_scroll('شربت كوب')
    shot('24_water_before_drink.png')
    tap('شربت كوب'); time.sleep(1)
    checks.append(('water in-app: after one cup', [n[0] for n in nodes(ui()) if 'من' in n[0] and 'أكواب' in n[0]][:3]))
    tap('تراجع'); time.sleep(1)
    checks.append(('water in-app: after undo', [n[0] for n in nodes(ui()) if 'من' in n[0] and 'أكواب' in n[0]][:3]))
    shot('24_water_goal2.png')
    # reset button (Belal's request): drink 2, cancel keeps, confirm clears
    def _cups():
        return [n[0] for n in nodes(ui()) if 'من' in n[0] and 'أكواب' in n[0]][:3]
    tap('شربت كوب'); time.sleep(1); tap('شربت كوب'); time.sleep(1)
    checks.append(('water reset: after two cups', _cups()))
    shot('26_water_reset_button.png')
    tap('إعادة ضبط', exact=True); time.sleep(1.5)
    shot('26_water_reset_dialog.png')
    tap('إلغاء', exact=True); time.sleep(1)
    checks.append(('water reset: after cancel (count must stay)', _cups()))
    tap('إعادة ضبط', exact=True); time.sleep(1.5)
    _n = len([x for x in nodes(ui()) if x[0] == 'إعادة ضبط'])
    tap('إعادة ضبط', exact=True, pick=max(_n - 1, 0)); time.sleep(1.5)
    checks.append(('water reset: after confirm (count must be 0)', _cups()))
    checks.append(('water reset: button hidden at 0', ['yes' if not any(x[0] == 'إعادة ضبط' for x in nodes(ui())) else 'NO']))
    shot('26_water_after_reset.png')
    for _ti, kind_label in enumerate(('جرّب آية', 'جرّب ذكر', 'جرّب دعاء')):
        if tap_scroll(kind_label):
            time.sleep(10)
            _sfx = '_picture_file_missing' if _ti == 3 else ''
            adb('shell', 'cmd', 'statusbar', 'expand-notifications'); time.sleep(3)
            shot('25_test_%s%s.png' % (kind_label.split()[-1], _sfx))
            if tap_any('Expand', exact=False):
                time.sleep(2)
                shot('25b_expanded_%s%s.png' % (kind_label.split()[-1], _sfx))
            checks.append(('test button %s: posted' % kind_label, ['%s | %s | %s' % x for x in posted()][-3:]))
            adb('shell', 'cmd', 'statusbar', 'collapse'); time.sleep(1)
    # water notification with its two buttons
    tap_scroll('جرّب الماء'); time.sleep(10)
    adb('shell', 'cmd', 'statusbar', 'expand-notifications'); time.sleep(3)
    shot('26_water_notification.png')
    if tap_any('Expand', exact=False):
        time.sleep(2)
        shot('26b_water_expanded.png')
    xmlw = ui()
    checks.append(('water notification buttons visible', [l for l in ('شربت', 'ذكّرني بعد') if l in xmlw]))
    # snooze first, on the card just shown (goal not reached yet): press remind-later, wait, expect it again
    checks.append(('snooze test: ids posted before pressing remind-later', ['%s | %s' % (x[0], x[1]) for x in posted()]))
    if not tap_any('ذكّرني بعد', exact=False):
        tap_any('دقيقة', exact=False)
    time.sleep(3)
    shot('26_snooze_pressed.png')
    checks.append(('snooze test: logcat after pressing remind-later', [l[-160:] for l in adb('logcat', '-d', '-s', 'flutter:I').splitlines() if 'wq_action' in l][-3:]))
    adb('shell', 'cmd', 'statusbar', 'collapse'); time.sleep(1)
    checks.append(('snooze test: ids posted right after pressing', ['%s | %s' % (x[0], x[1]) for x in posted()]))
    time.sleep(30)
    adb('shell', 'cmd', 'statusbar', 'expand-notifications'); time.sleep(3)
    shot('26_water_after_snooze.png')
    checks.append(('water snooze fired again after 20 s (test copy; real build 15 min)', ['%s | %s | %s' % x for x in posted()]))
    adb('shell', 'cmd', 'statusbar', 'collapse'); time.sleep(1)
    adb('shell', 'cmd', 'statusbar', 'expand-notifications'); time.sleep(3)
    tap_any('شربت', exact=True); time.sleep(4)
    checks.append(('logcat after pressing drank', [l[-160:] for l in adb('logcat', '-d', '-s', 'flutter:I').splitlines() if 'wq_action' in l][-6:]))
    adb('shell', 'cmd', 'statusbar', 'expand-notifications'); time.sleep(3)
    shot('26_water_after_drink1.png')
    checks.append(('after pressing drank (app closed? no, in background): posted', ['%s | %s | %s' % x for x in posted()][-4:]))
    tap('جرّب الماء'); time.sleep(10)
    adb('shell', 'cmd', 'statusbar', 'expand-notifications'); time.sleep(3)
    tap_any('شربت', exact=True); time.sleep(4)
    adb('shell', 'cmd', 'statusbar', 'expand-notifications'); time.sleep(3)
    shot('26_water_goal_reached.png')
    checks.append(('goal reached (goal is 2): posted', ['%s | %s | %s' % x for x in posted()][-4:]))
    adb('shell', 'cmd', 'statusbar', 'collapse'); time.sleep(1)
    # ================= alarm: qiyam / reminders that ring like an alarm =================
    try:
        def ring_records():
            t = adb('shell', 'dumpsys', 'notification', '--noredact')
            out = []
            for blk in t.split('NotificationRecord')[1:]:
                if 'pkg=%s' % PKG in blk[:400] and 'category=alarm' in blk:
                    out.append(blk[:7000])
            return out
        relaunch(); open_reminders()
        tap_scroll('جرّب المنبه'); time.sleep(9)
        shot('30_alarm_fired.png')
        recs = ring_records()
        if recs:
            b = recs[0]
            save('alarm_record.txt', b)
            fl = re.search(r'flags=0x([0-9a-fA-F]+)', b)
            flv = int(fl.group(1), 16) if fl else 0
            checks.append(('ALARM posted: category=alarm', ['yes (%d record)' % len(recs)]))
            checks.append(('ALARM flags (0x4 = insistent, repeats sound until stopped; 0x2 = ongoing)', ['0x%x insistent=%s ongoing=%s' % (flv, bool(flv & 4), bool(flv & 2))]))
            checks.append(('ALARM full-screen intent present', [str('fullScreenIntent' in b or 'fullScreen' in b)]))
            checks.append(('ALARM lines (sound, usage, importance)', [l.strip()[:160] for l in b.splitlines() if re.search(r'sound=|usage=|importance=|fullScreen|actions', l)][:8]))
        else:
            checks.append(('ALARM posted', ['NOT FOUND']))
        adb('shell', 'cmd', 'statusbar', 'expand-notifications'); time.sleep(3)
        shot('31_alarm_shade.png')
        # snooze, expect the same alarm back after 20 s (test copy)
        ok = tap_any('غفوة', exact=False)
        time.sleep(4)
        checks.append(('ALARM snooze pressed; alarm records right after', [str(ok), 'records=%d' % len(ring_records())]))
        adb('shell', 'cmd', 'statusbar', 'collapse'); time.sleep(1)
        time.sleep(30)
        checks.append(('ALARM back after snooze (20 s in test copy; real 5/10/15 min)', ['records=%d' % len(ring_records())]))
        adb('shell', 'cmd', 'statusbar', 'expand-notifications'); time.sleep(3)
        shot('32_alarm_after_snooze.png')
        ok = tap_any('إيقاف', exact=True)
        time.sleep(4)
        checks.append(('ALARM stop pressed; records after', [str(ok), 'records=%d' % len(ring_records())]))
        adb('shell', 'cmd', 'statusbar', 'collapse'); time.sleep(1)
        # ring screen when the notification is tapped
        open_reminders(); tap_scroll('جرّب المنبه'); time.sleep(9)
        adb('shell', 'cmd', 'statusbar', 'expand-notifications'); time.sleep(3)
        tap_any('هكذا يرنّ المنبه', exact=False); time.sleep(3)
        shot('33_ring_screen.png')
        checks.append(('ring screen shows stop and snooze', [l for l in ('إيقاف', 'غفوة') if l in ui()]))
        tap('إيقاف', exact=False); time.sleep(3)
        checks.append(('ring screen stop: records after', ['records=%d' % len(ring_records())]))
        # settings: qiyam switch and tone import
        adb('shell', 'input', 'keyevent', 'KEYCODE_WAKEUP')
        adb('shell', 'wm', 'dismiss-keyguard')
        relaunch()
        open_settings_tab()
        tap_row_switch('قيام الليل'); time.sleep(3)
        shot('34_qiyam_on.png')
        qal = [l.strip()[:150] for l in adb('shell', 'dumpsys', 'alarm').splitlines() if PKG in l and 'RTC_WAKEUP' in l]
        checks.append(('qiyam switch turned on: app RTC_WAKEUP alarm lines (30 days ahead)', ['count=%d' % len(qal)] + qal[:2]))
        checks.append(('qiyam switch state in UI', [n[0] for n in nodes(ui()) if 'قيام' in n[0]][:4]))
        to_top()
        for _i in range(3):
            if any(n[0] == 'قيام الليل' for n in nodes(ui())):
                break
            adb('shell', 'input', 'swipe', '160', '520', '160', '200', '300'); time.sleep(1)
        tap('قيام الليل', exact=True, dx=0); time.sleep(2)
        shot('35_qiyam_sheet.png')
        try:
            if tap('وقت المنبه', exact=False):
                time.sleep(2)
                shot('35b_qiyam_time_dialog.png')
                checks.append(('qiyam time dialog labels', [n[0][:40] for n in nodes(ui()) if any(k in n[0] for k in ('ص', 'م', 'وقت'))][:8]))
                if tap('مساءً', exact=False):
                    time.sleep(1)
                    shot('35c_qiyam_time_pm.png')
                tap('تم', exact=True); time.sleep(2)
                shot('35d_qiyam_after_done.png')
        except Exception as e:
            log.append('qiyam time dialog step failed: %r' % (e,))
        got = tap_scroll('اختيار', exact=True); time.sleep(4)
        shot('36_tone_picked.png')
        ch = adb('shell', 'dumpsys', 'notification', '--noredact')
        media = [l.strip()[:200] for l in ch.splitlines() if 'content://media' in l and ('sound' in l.lower())]
        checks.append(('tone from phone: picker pressed; channel sound is a media content URI', [str(got)] + (media[:2] or ['NOT FOUND'])))
        qal = [l.strip()[:150] for l in adb('shell', 'dumpsys', 'alarm').splitlines() if PKG in l and ('ALARM_CLOCK' in l or 'RTC_WAKEUP' in l)]
        checks.append(('qiyam scheduled: app alarm lines', ['count=%d' % len(qal)] + qal[:3]))
        au = adb('shell', 'dumpsys', 'audio')
        checks.append(('audio dump mentions alarm usage (not proof of sound)', [str('USAGE_ALARM' in au)]))
        adb('shell', 'input', 'keyevent', '4'); time.sleep(1)
    except Exception as e:
        log.append('alarm section stopped: %r' % (e,))
    # all 14 photo cards, rendered by the app itself on this emulator
    try:
        relaunch(); open_reminders()
        for _i in range(6):
            swipe_up()
        if tap_any('عرض كل البطاقات', exact=True):
            time.sleep(6)
            shot('28_all_14_cards.png')
            swipe_up(); swipe_up(); time.sleep(1)
            shot('28b_all_14_cards_bottom.png')
            checks.append(('all 14 cards screen opened (see 28_all_14_cards.png)', ['yes']))
            adb('shell', 'input', 'keyevent', '4'); time.sleep(1)
        else:
            checks.append(('all 14 cards screen opened', ['button NOT FOUND']))
    except Exception as ex:
        checks.append(('all 14 cards screen', ['error %s' % ex]))
    # the in-app count follows the notification button
    relaunch(); open_reminders()
    for _i in range(2):
        swipe_up()
    shot('27_water_count_after.png')
    checks.append(('water count shown in the app after the notification buttons', [n[0] for n in nodes(ui()) if 'من' in n[0] and 'أكواب' in n[0]][:3]))
except Exception as e:
    log.append('reminders section stopped: %r' % (e,))

save('dumpsys_notification.txt', adb('shell', 'dumpsys', 'notification', '--noredact'))
save('dumpsys_media_session.txt', adb('shell', 'dumpsys', 'media_session'))
save('ui_last.xml', ui())
logcat = adb('logcat', '-d')
save('logcat.txt', logcat)

# ---- audio URLs reachable from the runner
sys.path.insert(0, '.')

# ---- motion: record switching between the tabs and measure frame drops ----
try:
    back_to_tabs()
    adb('shell', 'dumpsys', 'gfxinfo', PKG, 'reset')
    rec = subprocess.Popen(['adb', 'shell', 'screenrecord', '--time-limit', '14', '--size', '540x1170', '/sdcard/nav.mp4'])
    time.sleep(1)
    for lab in ['الصلاة', 'اليوم', 'الإعدادات', 'اليوم', 'الصلاة', 'اليوم']:
        tap(lab, exact=True)
        time.sleep(1.6)
    rec.wait(timeout=40)
    adb('pull', '/sdcard/nav.mp4', os.path.join(OUT, 'nav.mp4'))
    g = adb('shell', 'dumpsys', 'gfxinfo', PKG)
    keep = [l.strip() for l in g.splitlines() if any(k in l for k in ('Total frames rendered', 'Janky frames', '50th percentile', '90th percentile', '95th percentile', '99th percentile'))]
    checks.append(('tab switching smoothness (emulator, software GPU: real phones are faster)', keep[:6]))
except Exception as ex:
    checks.append(('tab switching video', ['error %s' % ex]))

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
