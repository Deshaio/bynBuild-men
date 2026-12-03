import pathlib, re, shutil

main = pathlib.Path('android/app/src/main')
manifest = main / 'AndroidManifest.xml'
s = manifest.read_text(encoding='utf-8')
s = s.replace('<application',
              '<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n    <application', 1)
s = s.replace('</application>', '''
        <service android:name=".ScreeningService" android:exported="true"
            android:permission="android.permission.BIND_SCREENING_SERVICE">
            <intent-filter>
                <action android:name="android.telecom.CallScreeningService"/>
            </intent-filter>
        </service>
    </application>''', 1)
s = re.sub(r'android:label="[^"]*"', 'android:label="مين بيتصل"', s, count=1)
s = s.replace('@mipmap/ic_launcher', '@drawable/app_icon')
manifest.write_text(s, encoding='utf-8')

(main / 'res/drawable').mkdir(parents=True, exist_ok=True)
for name in ('app_icon.xml', 'ic_stat.xml'):
    shutil.copy('native/' + name, main / 'res/drawable' / name)
for name in ('MainActivity.kt', 'ScreeningService.kt'):
    shutil.copy('native/' + name, main / 'kotlin/com/mys/meen' / name)

gradle = pathlib.Path('android/app/build.gradle.kts')
gradle.write_text(gradle.read_text() + '''
android {
    defaultConfig { minSdk = 29 }
}
''')
