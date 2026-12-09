import os
M='android/app/src/main/AndroidManifest.xml'
s=open(M).read()
if 'OtaUpdateFileProvider' not in s:
    add='''
        <provider
            android:name="sk.fourq.otaupdate.OtaUpdateFileProvider"
            android:authorities="${applicationId}.ota_update_provider"
            android:exported="false"
            android:grantUriPermissions="true">
            <meta-data
                android:name="android.support.FILE_PROVIDER_PATHS"
                android:resource="@xml/filepaths" />
        </provider>
        <receiver
            android:name="sk.fourq.otaupdate.InstallResultReceiver"
            android:exported="false">
            <intent-filter>
                <action android:name="${applicationId}.ACTION_INSTALL_COMPLETE" />
            </intent-filter>
        </receiver>
    '''
    s=s.replace('</application>',add+'</application>',1)
    open(M,'w').write(s)
os.makedirs('android/app/src/main/res/xml',exist_ok=True)
open('android/app/src/main/res/xml/filepaths.xml','w').write('<?xml version="1.0" encoding="utf-8"?>\n<paths xmlns:android="http://schemas.android.com/apk/res/android">\n    <files-path name="internal_apk_storage" path="ota_update/" />\n</paths>\n')
print(open(M).read())
