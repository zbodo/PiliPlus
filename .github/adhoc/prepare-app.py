#!/usr/bin/env python3
"""从 ipa 里读元数据，生成 info.json / icon.png（manifest 由服务端按签名令牌动态生成）到输出目录。
最后一行输出 '<bundle_id> <构建目录名>'，构建目录名 = <version>-<build>，与服务端 builds.py 的规则一致。
用法: prepare-app.py <ipa> <outdir>"""
import sys, zipfile, plistlib, json, os, re, subprocess, datetime, shutil


def _clean(s):
    s = re.sub(r'[^A-Za-z0-9.]', '_', (s or '').strip()) or '0'
    return s if s[0].isalnum() else '0' + s


def build_dir_name(version, build):      # 必须与服务端 auth-service/builds.py 的 build_dir_name 保持一致
    return f'{_clean(version)[:63]}-{_clean(build)[:63]}'


ipa, out = sys.argv[1:3]
os.makedirs(out, exist_ok=True)
z = zipfile.ZipFile(ipa)
app = next(n.split('/')[1] for n in z.namelist() if re.match(r'Payload/[^/]+\.app/Info\.plist$', n))
info = plistlib.loads(z.read(f'Payload/{app}/Info.plist'))
bid = info['CFBundleIdentifier']
title = info.get('CFBundleDisplayName') or info.get('CFBundleName') or bid
ver = info.get('CFBundleShortVersionString', '0')
build = info.get('CFBundleVersion', '')
# 图标：挑 iPhone 60x60@2x 或最大的 AppIcon png。macOS 用 sips 还原 iOS 优化过的 PNG；没有 sips 就直接用原图
icons = sorted([n for n in z.namelist() if re.match(rf'Payload/{re.escape(app)}/AppIcon[^/]*\.png$', n)],
               key=lambda n: (('60x60@2x' not in n), -z.getinfo(n).file_size))
has_icon = False
if icons:
    raw = f'{out}/_raw.png'
    open(raw, 'wb').write(z.read(icons[0]))
    if shutil.which('sips'):
        r = subprocess.run(['sips', '-s', 'format', 'png', '-z', '180', '180', raw, '--out', f'{out}/icon.png'], capture_output=True)
        has_icon = r.returncode == 0 and os.path.exists(f'{out}/icon.png')
    os.remove(raw)
meta = {'bundle_id': bid, 'title': title, 'version': ver, 'build': build,
        'min_os': info.get('MinimumOSVersion', ''), 'size': os.path.getsize(ipa),
        'build_id': build_dir_name(ver, build),
        'updated': datetime.datetime.now().astimezone().isoformat(timespec='seconds'), 'icon': has_icon}
json.dump(meta, open(f'{out}/info.json', 'w'), ensure_ascii=False, indent=1)
print(bid, build_dir_name(ver, build))
