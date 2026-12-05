#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

case "${1-}" in
  '') name=StudyFarm; configuration=release; flags=() ;;
  --dev) name=StudyFarm-Dev; configuration=debug; flags=(-Xswiftc -DSTUDYFARM_DEVELOPMENT) ;;
  *) printf 'Использование: %s [--dev]\n' "$0" >&2; exit 64 ;;
esac
if [[ $# -gt 1 ]]; then
  printf 'Использование: %s [--dev]\n' "$0" >&2
  exit 64
fi
if [[ "$(uname -s)" != Darwin ]]; then
  printf 'Для сборки StudyFarm.app нужна macOS с Xcode 15 или новее.\n' >&2
  exit 1
fi
if ! xcrun --sdk macosx --show-sdk-path >/dev/null; then
  printf 'Установите Xcode или его Command Line Tools и выберите активный SDK.\n' >&2
  exit 1
fi

scratch="$root/.build/$name"
build_args=(--scratch-path "$scratch" --configuration "$configuration")
# Bash 3.2 ships with macOS and treats empty arrays as unset under set -u.
if [[ "$name" == StudyFarm-Dev ]]; then
  build_args+=("${flags[@]}")
fi
xcrun swift build "${build_args[@]}" --product StudyFarm
if [[ "$name" == StudyFarm ]]; then
  xcrun swift build "${build_args[@]}" --product StudyFarmWidget
fi
binary_dir="$(xcrun swift build "${build_args[@]}" --show-bin-path)"

mkdir -p "$root/dist"
staging="$(mktemp -d "$root/dist/.studyfarm.XXXXXXXX")"
trap 'rm -rf "$staging"' EXIT
app="$staging/$name.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
install -m 755 "$binary_dir/StudyFarm" "$app/Contents/MacOS/StudyFarm"
install -m 644 Resources/Info.plist "$app/Contents/Info.plist"
install -m 644 Resources/StudyFarm.icns "$app/Contents/Resources/StudyFarm.icns"
if [[ "$name" == StudyFarm-Dev ]]; then
  /usr/libexec/PlistBuddy -c 'Set :CFBundleIdentifier app.studyfarm.local.development' "$app/Contents/Info.plist"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleDisplayName StudyFarm Dev' "$app/Contents/Info.plist"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleName StudyFarm Dev' "$app/Contents/Info.plist"
  /usr/libexec/PlistBuddy -c 'Delete :CFBundleURLTypes' "$app/Contents/Info.plist"
else
  widget="$app/Contents/PlugIns/StudyFarmWidget.appex"
  mkdir -p "$widget/Contents/MacOS"
  install -m 755 "$binary_dir/StudyFarmWidget" "$widget/Contents/MacOS/StudyFarmWidget"
  install -m 644 Resources/WidgetInfo.plist "$widget/Contents/Info.plist"
  plutil -lint "$widget/Contents/Info.plist"
  codesign --force --sign - --entitlements Resources/Widget.entitlements "$widget"
fi

plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
destination="$root/dist/$name.app"
if [[ -e "$destination" ]]; then
  mv "$destination" "$staging/previous.app"
fi
if ! mv "$app" "$destination"; then
  if [[ -d "$staging/previous.app" ]]; then mv "$staging/previous.app" "$destination"; fi
  exit 1
fi
printf '\n%s\n' "$destination"
