"""Patches the generated android/ project (run from the repo root, after `flutter create`).
 - INTERNET + REQUEST_INSTALL_PACKAGES permissions, TTS query
 - FileProvider for installing downloaded updates
 - MainActivity with the update-installer channel
 - androidx.core dependency"""
import glob, os, re, sys

MANIFEST = 'android/app/src/main/AndroidManifest.xml'
s = open(MANIFEST, encoding='utf-8').read()

perms = ''
for p in ('android.permission.INTERNET', 'android.permission.REQUEST_INSTALL_PACKAGES'):
    if p not in s:
        perms += '<uses-permission android:name="%s"/>\n' % p
if perms:
    s = s.replace('<application', perms + '<application', 1)

provider = ('<provider android:name="androidx.core.content.FileProvider" '
            'android:authorities="${applicationId}.updateprovider" android:exported="false" '
            'android:grantUriPermissions="true">'
            '<meta-data android:name="android.support.FILE_PROVIDER_PATHS" android:resource="@xml/update_paths"/>'
            '</provider>')
if 'updateprovider' not in s:
    s = s.replace('</application>', provider + '</application>', 1)

tts = '<intent><action android:name="android.intent.action.TTS_SERVICE"/></intent>'
if 'TTS_SERVICE' not in s:
    if '</queries>' in s:
        s = s.replace('</queries>', tts + '</queries>', 1)
    else:
        s = s.replace('</manifest>', '<queries>' + tts + '</queries></manifest>', 1)
open(MANIFEST, 'w', encoding='utf-8').write(s)

os.makedirs('android/app/src/main/res/xml', exist_ok=True)
open('android/app/src/main/res/xml/update_paths.xml', 'w').write(open('android_native/update_paths.xml').read())

# MainActivity
found = glob.glob('android/app/src/main/**/MainActivity.*', recursive=True)
if not found:
    sys.exit('MainActivity not found')
old = found[0]
pkg = None
m = re.search(r'^\s*package\s+([\w.]+)', open(old, encoding='utf-8').read(), re.M)
if m:
    pkg = m.group(1)
if not pkg:
    pkg = 'com.crazytuktuk.tuktuk_game'
target = os.path.join(os.path.dirname(old), 'MainActivity.kt')
code = open('android_native/MainActivity.kt.tpl', encoding='utf-8').read().replace('__PACKAGE__', pkg)
if old != target:
    os.remove(old)
open(target, 'w', encoding='utf-8').write(code)

# androidx.core dependency (works for both build.gradle and build.gradle.kts)
for g in ('android/app/build.gradle.kts', 'android/app/build.gradle'):
    if os.path.exists(g):
        txt = open(g, encoding='utf-8').read()
        if 'androidx.core:core:' not in txt:
            txt += '\n\ndependencies {\n    implementation("androidx.core:core:1.13.1")\n}\n'
            open(g, 'w', encoding='utf-8').write(txt)
        break
print('android patched, package =', pkg)
