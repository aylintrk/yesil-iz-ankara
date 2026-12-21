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
# Web bağlantılarını (DOA, belediye haritası) açabilmek için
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
text = text.replace('android:label="yesil_iz_ankara"', 'android:label="Yeşil İz Ankara"')
text = text.replace('android:label="Flutter Demo"', 'android:label="Yeşil İz Ankara"')
manifest.write_text(text, encoding='utf-8')

# Paket adı Firebase'e kayıtlı adla aynı olmalı: org.yesilizankara.app
import re
for gradle in [Path('android/app/build.gradle.kts'), Path('android/app/build.gradle')]:
    if gradle.exists():
        g = gradle.read_text(encoding='utf-8')
        g = re.sub(r'applicationId\s*=?\s*"[^"]+"', 'applicationId = "org.yesilizankara.app"', g, count=1)
        gradle.write_text(g, encoding='utf-8')
        print('Paket adı: org.yesilizankara.app')
print('Android izinleri ve uygulama adı ayarlandı.')
