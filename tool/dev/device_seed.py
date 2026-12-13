"""Seed a *debug* CycleCare build on an emulator with the fictional shot data.

  flutter test --dart-define=SHOTS=true test/shots/device_seed_export_test.dart
  py -3 -I tool/dev/device_seed.py build/shots/device-seed.json <adb path>

Writes FlutterSharedPreferences.xml through `run-as` (debug builds only), so
on-device screenshots show the same records as the screenshot matrix. Never
use against a device holding real data: it replaces the app's preferences.
"""
import json
import subprocess
import sys
from xml.sax.saxutils import escape, quoteattr

PKG = 'com.lekhanpro.cyclecare'
JSON_LIST = 'VGhpcyBpcyB0aGUgcHJlZml4IGZvciBhIGxpc3Qu!'
DOUBLE = 'VGhpcyBpcyB0aGUgcHJlZml4IGZvciBEb3VibGUu'


def entry(key, item):
    name = quoteattr('flutter.' + key)
    kind, value = item['type'], item['value']
    if kind == 'bool':
        return f'    <boolean name={name} value="{str(value).lower()}" />'
    if kind == 'int':
        return f'    <long name={name} value="{value}" />'
    if kind == 'double':
        return f'    <string name={name}>{escape(DOUBLE + repr(value))}</string>'
    if kind == 'list':
        return f'    <string name={name}>{escape(JSON_LIST + json.dumps(value))}</string>'
    return f'    <string name={name}>{escape(str(value))}</string>'


def main():
    seed = json.load(open(sys.argv[1], encoding='utf-8'))
    body = '\n'.join(entry(k, v) for k, v in seed.items())
    xml = ("<?xml version='1.0' encoding='utf-8' standalone='yes' ?>\n<map>\n"
           + body + '\n</map>\n')
    adb = sys.argv[2]
    subprocess.run([adb, 'shell', 'am', 'force-stop', PKG], check=True)
    subprocess.run([adb, 'shell', f'run-as {PKG} mkdir -p shared_prefs'], check=True)
    subprocess.run([adb, 'shell', f'run-as {PKG} sh -c "cat > shared_prefs/FlutterSharedPreferences.xml"'],
                   input=xml.encode('utf-8'), check=True)
    print('seeded', len(seed), 'keys')


if __name__ == '__main__':
    main()
