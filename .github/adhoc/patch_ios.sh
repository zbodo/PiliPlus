#!/bin/bash
# patch.ps1 iOS 的 bash 版。补丁清单与顺序需与 lib/scripts/patch.ps1 保持一致。
set -euo pipefail
WS="${GITHUB_WORKSPACE:-$PWD}"
cd "$WS"
S=lib/scripts

apply() { git apply "$1" && echo "$1 applied"; }

# 1. 应用本身的补丁
apply $S/bottom_sheet_ios_piliplus.patch
apply $S/geetest_ios.patch

# 2. Flutter SDK 补丁
FLUTTER_ROOT="${FLUTTER_ROOT:-$(dirname "$(dirname "$(readlink -f "$(command -v flutter)" 2>/dev/null || command -v flutter)")")}"
echo "FLUTTER_ROOT=$FLUTTER_ROOT"
export GIT_AUTHOR_NAME=ci GIT_AUTHOR_EMAIL=example@example.com GIT_COMMITTER_NAME=ci GIT_COMMITTER_EMAIL=example@example.com
SDK_PATCHES=(
  modal_barrier text_selection mouse_cursor image_anim layout_builder navigation_drawer
  popup_menu fab null_safety_for_selectable_region selectable_region editable_text text_field
  scroll_position scrollable scrollable_gesture draggable_scrollable_sheet scaffold text
  text_painter sliver refresh_indicator double_tap_gesture media_query
  # iOS 专属
  scroll_view bottom_sheet_ios_flutter navigator
)
cd "$FLUTTER_ROOT"
for p in "${SDK_PATCHES[@]}"; do apply "$WS/$S/$p.patch"; done
cd "$WS"

# 3. pub 包补丁（material_ui / cupertino_ui）
PUB_CACHE_DIR="${PUB_CACHE:-$HOME/.pub-cache}/hosted/pub.dev"
find_pkg() { ls -d "$PUB_CACHE_DIR"/"$1"-* 2>/dev/null | sort -V | tail -1; }

# 先删旧缓存，保证 pub get 拉到干净的包
old=$(find_pkg material_ui || true); [ -z "$old" ] || rm -rf "$old"
flutter pub get

patch_pkg() { # <包名> <补丁文件...>
  local pkg="$1"; shift
  local dir; dir=$(find_pkg "$pkg")
  [ -n "$dir" ] || { echo "$pkg package not found in pub cache"; exit 1; }
  echo "$pkg dir: $dir"
  (cd "$dir" && for p in "$@"; do apply "$WS/$p"; done)
}
perl -pi -e 's/\r$//' $S/material/*.patch $S/cupertino/*.patch
patch_pkg material_ui \
  $S/material/modal_barrier_material.patch $S/material/navigation_drawer.patch $S/material/popup_menu.patch \
  $S/material/fab.patch $S/material/text_field.patch $S/material/scaffold.patch $S/material/refresh_indicator.patch \
  $S/material/tabs.patch $S/material/bottom_sheet_ios_flutter_material.patch
patch_pkg cupertino_ui $S/cupertino/bottom_sheet_ios_flutter.patch
