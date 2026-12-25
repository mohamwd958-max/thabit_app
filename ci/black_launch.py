import glob
for f in glob.glob('android/app/src/main/res/**/*.xml', recursive=True):
    s = open(f).read()
    n = s.replace('@android:color/white', '@android:color/black')
    if n != s:
        open(f, 'w').write(n)
        print('patched', f)

# Android 12+ system splash: it enlarges the launcher icon into a big blurry shape. Replace with plain black, no icon.
import os
base = 'android/app/src/main/res'
os.makedirs(base + '/drawable', exist_ok=True)
open(base + '/drawable/splash_empty.xml', 'w').write('<?xml version="1.0" encoding="utf-8"?>\n<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle"><solid android:color="#00000000"/><size android:width="1dp" android:height="1dp"/></shape>\n')
st = '''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <style name="LaunchTheme" parent="@android:style/Theme.Black.NoTitleBar">
        <item name="android:windowSplashScreenBackground">#000000</item>
        <item name="android:windowSplashScreenAnimatedIcon">@drawable/splash_empty</item>
        <item name="android:windowSplashScreenIconBackgroundColor">#000000</item>
        <item name="android:windowBackground">@drawable/launch_background</item>
        <item name="android:forceDarkAllowed">false</item>
    </style>
    <style name="NormalTheme" parent="@android:style/Theme.Black.NoTitleBar">
        <item name="android:windowBackground">@android:color/black</item>
    </style>
</resources>
'''
for q in ('values-v31', 'values-night-v31'):
    os.makedirs(base + '/' + q, exist_ok=True)
    open(base + '/' + q + '/styles.xml', 'w').write(st)
print('splash patched')
