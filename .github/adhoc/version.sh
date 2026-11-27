#!/bin/bash
# build.ps1 的 bash 版（仅 iOS 用）：写入版本号、生成 pili_release.json、导出 version 到 GITHUB_ENV
set -euo pipefail
name=$(sed -nE 's/^version:[[:space:]]*([0-9.]+).*/\1/p' pubspec.yaml | head -1)
[ -n "$name" ] || { echo "version not found"; exit 1; }
code=$(git rev-list --count HEAD | tr -d ' ')
hash=$(git rev-parse HEAD)
sed -i '' -E "s/^version:.*/version: $name+$code/" pubspec.yaml
printf '{"pili.name":"%s","pili.code":%s,"pili.hash":"%s","pili.time":%s}\n' "$name" "$code" "$hash" "$(date +%s)" > pili_release.json
cat pili_release.json
[ -z "${GITHUB_ENV:-}" ] || echo "version=$name+$code" >> "$GITHUB_ENV"
