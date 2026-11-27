#!/usr/bin/env python3
"""从 ipa 里读元数据，生成 info.json / icon.png（manifest 由服务端按签名令牌动态生成） 到输出目录。
用法: prepare-app.py <ipa> <outdir>"""
import sys, zipfile, plistlib, json, os, re, subprocess, datetime
ipa, out = sys.argv[1:3]
os.makedirs(out, exist_ok=True)
z = zipfile.ZipFile(ipa)
app = next(n.split('/')[1] for n in z.namelist() if re.match(r'Payload/[^/]+\.app/Info\.plist$', n))
info = plistlib.loads(z.read(f'Payload/{app}/Info.plist'))
bid = info['CFBundleIdentifier']
title = info.get('CFBundleDisplayName') or info.get('CFBundleName') or bid
ver = info.get('CFBundleShortVersionString', '0')
build = info.get('CFBundleVersion', '')
# 图标：挑 iPhone 60x60@2x 或最大的 AppIcon png，sips 还原 iOS 优化过的 PNG
icons = sorted([n for n in z.namelist() if re.match(rf'Payload/{re.escape(app)}/AppIcon[^/]*\.png$', n)],
               key=lambda n: (('60x60@2x' not in n), -z.getinfo(n).file_size))
has_icon = False
if icons:
    raw = f'{out}/_raw.png'
    open(raw, 'wb').write(z.read(icons[0]))
    r = subprocess.run(['sips', '-s', 'format', 'png', '-z', '180', '180', raw, '--out', f'{out}/icon.png'], capture_output=True)
    has_icon = r.returncode == 0 and os.path.exists(f'{out}/icon.png')
    os.remove(raw)
meta = {'bundle_id': bid, 'title': title, 'version': ver, 'build': build,
        'min_os': info.get('MinimumOSVersion', ''), 'size': os.path.getsize(ipa),
        'updated': datetime.datetime.now().astimezone().isoformat(timespec='seconds'), 'icon': has_icon}
json.dump(meta, open(f'{out}/info.json', 'w'), ensure_ascii=False, indent=1)
print(bid)
