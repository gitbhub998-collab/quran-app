"""Shrinks the bundled Noto Sans Arabic fonts: keeps basic Latin, Arabic, Arabic-Indic
digits, quran marks and punctuation, drops hinting and unused scripts.
The KFGQPC Hafs font is never touched: its license forbids modifying it."""
import glob, subprocess, sys
UNI = ('U+0020-007E,U+00A0,U+00B7,U+00D7,U+060C,U+061B,U+061F,U+0600-06FF,U+FD3E-FD3F,'
       'U+200C-200F,U+2010-2027,U+2030-203A,U+25CC,U+2212,'
       # extra Arabic blocks: Arabic Supplement, Extended, presentation forms
       # (ligatures such as the ﷺ sign U+FDFA are kept, not left to fallback)
       'U+0750-077F,U+08A0-08FF,U+FB50-FDFF,U+FE70-FEFF')
for f in glob.glob('assets/fonts/*.ttf'):
    if 'KFGQPC' in f:
        continue
    out = f + '.sub'
    subprocess.check_call([sys.executable, '-m', 'fontTools.subset', f, '--unicodes=' + UNI,
        '--layout-features=*', '--no-hinting', '--desubroutinize', '--notdef-outline',
        '--glyph-names', '--output-file=' + out])
    import os
    print(f, os.path.getsize(f), '->', os.path.getsize(out))
    os.replace(out, f)
