#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
app="$root/build/Deadline.app"
target="/Applications/Deadline.app"
bundle_id="dev.shuvo.deadline"
install=false

for arg in "$@"; do
  case "$arg" in
    --install) install=true ;;
    *) echo "Usage: $0 [--install]" >&2; exit 2 ;;
  esac
done

check_target() {
  [[ -e "$target" || -L "$target" ]] || return 0
  local existing
  existing="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$target/Contents/Info.plist" 2>/dev/null || true)"
  if [[ "$existing" != "$bundle_id" ]]; then
    echo "Error: $target belongs to '${existing:-unknown}', not $bundle_id. Nothing was replaced." >&2
    exit 1
  fi
}

if $install; then
  check_target
fi

swift build -c release --package-path "$root"
bin="$(swift build -c release --package-path "$root" --show-bin-path)"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin/Deadline" "$app/Contents/MacOS/Deadline"
cp "$root/Resources/Info.plist" "$app/Contents/Info.plist"
cp "$root/Resources/AppIcon.icns" "$root/Resources/Logo.png" "$app/Contents/Resources/"
for bundle in "$bin"/*.bundle; do
  [[ -e "$bundle" ]] && ditto "$bundle" "$app/Contents/Resources/$(basename "$bundle")"
done

codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "Built $app"

if $install; then
  check_target
  pkill -x Deadline || true
  for _ in {1..50}; do
    pgrep -x Deadline >/dev/null || break
    sleep 0.1
  done
  if pgrep -x Deadline >/dev/null; then
    echo "Error: Deadline is still running. Nothing was replaced." >&2
    exit 1
  fi
  rm -rf "$target"
  ditto "$app" "$target"
  open "$target"
  echo "Installed $target"
fi
