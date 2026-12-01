"""Quick size preview: installs the emulator copy and takes one screenshot of every tab."""
import os, re, subprocess, time
import xml.etree.ElementTree as ET

OUT = 'ci-out'
PKG = 'com.belal.quran_app'
APK = 'build/app/outputs/flutter-apk/app-release.apk'
os.makedirs(OUT, exist_ok=True)
log = []


def adb(*a):
    try:
        r = subprocess.run(['adb', *a], capture_output=True, text=True, timeout=90)
    except subprocess.TimeoutExpired:
        return ''
    return r.stdout or ''


def shot(name):
    with open(os.path.join(OUT, name), 'wb') as f:
        f.write(subprocess.run(['adb', 'exec-out', 'screencap', '-p'], capture_output=True, timeout=60).stdout)


def nodes():
    adb('shell', 'uiautomator', 'dump', '/sdcard/ui.xml')
    try:
        root = ET.fromstring(adb('exec-out', 'cat', '/sdcard/ui.xml'))
    except Exception:
        return []
    out = []
    for n in root.iter('node'):
        d = n.get('content-desc') or ''
        m = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', n.get('bounds') or '')
        if d and m:
            x1, y1, x2, y2 = map(int, m.groups())
            out.append((d, (x1 + x2) // 2, (y1 + y2) // 2))
    return out


def tap(label):
    for _ in range(4):
        for d, x, y in nodes():
            pass
        c = [n for n in nodes() if label in n[0]]
        if c:
            d, x, y = max(c, key=lambda n: n[2])
            adb('shell', 'input', 'tap', str(x), str(y))
            log.append('tap OK: ' + label + ' | ' + d[:30])
            return True
        time.sleep(2)
    log.append('tap MISSING: %s | seen: %s' % (label, ' ; '.join(sorted(set(n[0][:25] for n in nodes()))[:30])))
    return False


def launch():
    adb('shell', 'am', 'force-stop', PKG)
    adb('shell', 'monkey', '-p', PKG, '-c', 'android.intent.category.LAUNCHER', '1')
    time.sleep(9)


print(subprocess.run(['adb', 'install', '-r', APK], capture_output=True, text=True).stdout)
for p in ('POST_NOTIFICATIONS', 'ACCESS_FINE_LOCATION', 'ACCESS_COARSE_LOCATION'):
    adb('shell', 'pm', 'grant', PKG, 'android.permission.' + p)
tabs = ['الإذاعة', 'القرّاء', 'الصلاة', 'اليوم', 'الإعدادات']
for tag, size, dens in (('small', None, None), ('phone', '1080x2400', '420')):
    if size:
        adb('shell', 'wm', 'size', size)
        adb('shell', 'wm', 'density', dens)
    launch()
    if tap('تخطي'):
        time.sleep(4)
    for i, t in enumerate(tabs):
        if tap(t):
            time.sleep(3)
        shot('%s_%d.png' % (tag, i))
    # the Today tab a bit lower, to see the cards
    tap('اليوم'); time.sleep(2)
    adb('shell', 'input', 'swipe', '200', '900', '200', '300', '400') if size else adb('shell', 'input', 'swipe', '160', '480', '160', '120', '400')
    time.sleep(2)
    shot('%s_today_scrolled.png' % tag)
    if tag == 'small':
        try:
            launch()
            if tap('تخطي'):
                time.sleep(3)
            tap('الإعدادات'); time.sleep(3)
            found = False
            for _i in range(10):
                if any('قيام الليل' in d for d, x, y in nodes()):
                    found = True
                    break
                adb('shell', 'input', 'swipe', '160', '520', '160', '200', '300'); time.sleep(1)
            log.append('qiyam row found: %s' % found)
            shot('qiyam_0_settings.png')
            c = [n for n in nodes() if 'قيام الليل' in n[0]]
            if c:
                d, x, y = c[0]
                adb('shell', 'input', 'tap', '160', str(y)); time.sleep(2)
            shot('qiyam_1_sheet.png')
            log.append('sheet nodes: ' + ' ; '.join(sorted(set(n[0][:25] for n in nodes()))[:30]))
            if tap('وقت المنبه'):
                time.sleep(2)
                shot('qiyam_2_time_dialog.png')
                log.append('dialog nodes: ' + ' ; '.join(sorted(set(n[0][:25] for n in nodes()))[:30]))
                if tap('مساءً'):
                    time.sleep(1)
                    shot('qiyam_3_pm.png')
                if tap('صباحًا'):
                    time.sleep(1)
                    shot('qiyam_4_am.png')
                tap('تم'); time.sleep(2)
                shot('qiyam_5_after_done.png')
        except Exception as e:
            log.append('qiyam step failed: %r' % (e,))
with open(os.path.join(OUT, 'log.txt'), 'w', encoding='utf-8') as f:
    f.write(adb('shell', 'wm', 'size') + adb('shell', 'wm', 'density') + '\n'.join(log))
