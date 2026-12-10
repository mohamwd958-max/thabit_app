import os, shutil
M = 'android/app/src/main/AndroidManifest.xml'
s = open(M).read()
if 'POST_NOTIFICATIONS' not in s:
    s = s.replace('<application', '<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n    <application', 1)
    open(M, 'w').write(s)
s = open(M).read()
if 'RECORD_AUDIO' not in s:
    s = s.replace('<application', '<uses-permission android:name="android.permission.RECORD_AUDIO"/>\n    <application', 1)
    open(M, 'w').write(s)
d = 'android/app/src/main/res/drawable'
os.makedirs(d, exist_ok=True)
shutil.copy('assets/logo_white.png', d + '/ic_stat_thabit.png')
# keep the resource when shrinking
os.makedirs('android/app/src/main/res/raw', exist_ok=True)
open('android/app/src/main/res/raw/keep.xml', 'w').write('<?xml version="1.0" encoding="utf-8"?>\n<resources xmlns:tools="http://schemas.android.com/tools" tools:keep="@drawable/ic_stat_thabit" />\n')
print('notif icon ready')
