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
text = text.replace('android:label="yesil_iz_ankara"', 'android:label="Yeşil İz Ankara"')
text = text.replace('android:label="Flutter Demo"', 'android:label="Yeşil İz Ankara"')
manifest.write_text(text, encoding='utf-8')
print('Android izinleri ve uygulama adı ayarlandı.')
