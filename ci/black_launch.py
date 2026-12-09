import glob
for f in glob.glob('android/app/src/main/res/**/*.xml', recursive=True):
    s = open(f).read()
    n = s.replace('@android:color/white', '@android:color/black')
    if n != s:
        open(f, 'w').write(n)
        print('patched', f)
