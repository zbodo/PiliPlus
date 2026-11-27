#!/bin/bash
# 用法: upload.sh <ipa>   需要环境变量 VPS SSH_PORT，且 ssh 已配置好
# 新布局：apps/<bundle id>/builds/<version>-<build>/{app.ipa,icon.png,info.json}
# 同应用的旧构建保留；同 version+build 再传只替换它自己；info.json 最后写入（没有它的构建在站点上不可见）。
# 专用密钥只能走远端网关 adhoc-gate.sh：begin / verify <bundle id> <构建目录名> 和限制在 apps/ 的 rsync。
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ipa="$1"
SSH_OPTS="-p ${SSH_PORT:-22} -o BatchMode=yes -o ServerAliveInterval=10 -o ServerAliveCountMax=6 -o ConnectTimeout=15"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
line=$(python3 "$HERE/prepare-app.py" "$ipa" "$tmp" | tail -1)
bid=${line% *}; bdir=${line#* }
[[ "$bid" =~ ^[A-Za-z0-9][A-Za-z0-9.-]*$ ]] || { echo "bundle id 不合法"; exit 1; }
[[ "$bdir" =~ ^[A-Za-z0-9][A-Za-z0-9._]*-[A-Za-z0-9._]+$ ]] || { echo "构建目录名不合法"; exit 1; }
dest="$bid/builds/$bdir"
echo "→ $bid  构建 $bdir"
# 建目录并删掉旧 info.json（该构建在站点上暂时不可见），再传文件；失败要明确报错，不吞输出
ssh $SSH_OPTS "$VPS" "begin $bid $bdir" || { echo "远端网关拒绝 begin（网关或脚本版本不匹配？）"; exit 1; }
n=0
until rsync -q -e "ssh $SSH_OPTS" --partial --inplace "$ipa" "$VPS:$dest/app.ipa"; do
  n=$((n+1)); [ $n -ge 10 ] && { echo "上传重试 10 次仍失败"; exit 1; }
  sleep 5
done
[ -f "$tmp/icon.png" ] && rsync -q -e "ssh $SSH_OPTS" "$tmp/icon.png" "$VPS:$dest/icon.png"
rsync -q -e "ssh $SSH_OPTS" "$tmp/info.json" "$VPS:$dest/"
ssh $SSH_OPTS "$VPS" "verify $bid $bdir" || { echo "远端校验失败"; exit 1; }
echo "✓ 已上传 $bid $bdir"
