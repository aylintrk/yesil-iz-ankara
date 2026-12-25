from pathlib import Path

manifest = Path('android/app/src/main/AndroidManifest.xml')
if not manifest.exists():
    raise SystemExit('Android manifest bulunamadı. Önce flutter create --platforms=android . çalıştırın.')
text = manifest.read_text(encoding='utf-8')
permissions = '''    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
    <uses-permission android:name="android.permission.CAMERA" />
'''
if 'android.permission.ACCESS_FINE_LOCATION' not in text:
    text = text.replace('<application', permissions + '    <application', 1)
# url_launcher icin
https_query = '''        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="https" />
        </intent>
'''
if 'android:scheme="https"' not in text:
    if '<queries>' in text:
        text = text.replace('<queries>', '<queries>\n' + https_query, 1)
    else:
        text = text.replace('</manifest>', '    <queries>\n' + https_query + '    </queries>\n</manifest>', 1)
# qr: yesiliz:// linkleri uygulamayi acsin (app_links)
deep_link = '''            <intent-filter>
                <action android:name="android.intent.action.VIEW" />
                <category android:name="android.intent.category.DEFAULT" />
                <category android:name="android.intent.category.BROWSABLE" />
                <data android:scheme="yesiliz" />
            </intent-filter>
            <meta-data android:name="flutter_deeplinking_enabled" android:value="false" />
'''
if 'android:scheme="yesiliz"' not in text:
    text = text.replace('        </activity>', deep_link + '        </activity>', 1)
text = text.replace('android:label="yesil_iz_ankara"', 'android:label="Yeşil İz Ankara"')
text = text.replace('android:label="Flutter Demo"', 'android:label="Yeşil İz Ankara"')
manifest.write_text(text, encoding='utf-8')

# firebase'deki paket adi
import re
for gradle in [Path('android/app/build.gradle.kts'), Path('android/app/build.gradle')]:
    if gradle.exists():
        g = gradle.read_text(encoding='utf-8')
        g = re.sub(r'applicationId\s*=?\s*"[^"]+"', 'applicationId = "org.yesilizankara.app"', g, count=1)
        gradle.write_text(g, encoding='utf-8')
        print('Paket adı: org.yesilizankara.app')
print('Android izinleri ve uygulama adı ayarlandı.')
