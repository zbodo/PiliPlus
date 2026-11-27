#!/bin/bash
# 用法: upload.sh <ipa>   需要环境变量 VPS SSH_PORT，且 ssh 已配置好
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ipa="$1"
SSH_OPTS="-p ${SSH_PORT:-22} -o BatchMode=yes -o ServerAliveInterval=10 -o ServerAliveCountMax=6 -o ConnectTimeout=15"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
bid=$(python3 "$HERE/prepare-app.py" "$ipa" "$tmp")
[[ "$bid" =~ ^[A-Za-z0-9.-]+$ ]] || { echo "bundle id 不合法"; exit 1; }
dest="$bid"
# 专用密钥只能走远端网关：mkdir/verify <bundle id> 和限制在 apps/ 的 rsync
ssh $SSH_OPTS "$VPS" "mkdir $bid" >/dev/null 2>&1
# 先传 ipa，最后传 info.json，避免手机拿到新信息却下到旧包
n=0
until rsync -q -e "ssh $SSH_OPTS" --partial --inplace "$ipa" "$VPS:$dest/app.ipa" >/dev/null 2>&1; do
  n=$((n+1)); [ $n -ge 10 ] && { echo "上传重试 10 次仍失败"; exit 1; }
  sleep 5
done
[ -f "$tmp/icon.png" ] && rsync -q -e "ssh $SSH_OPTS" "$tmp/icon.png" "$VPS:$dest/icon.png" >/dev/null 2>&1
rsync -q -e "ssh $SSH_OPTS" "$tmp/info.json" "$VPS:$dest/" >/dev/null 2>&1
ssh $SSH_OPTS "$VPS" "verify $bid" >/dev/null 2>&1 || { echo "远端校验失败"; exit 1; }
echo "✓ 已上传 $bid"
