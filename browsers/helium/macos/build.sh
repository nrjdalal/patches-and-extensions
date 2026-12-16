#!/usr/bin/env bash
# Build Neeraj's patched Helium for macOS (Apple Silicon) from imputnet/helium-macos.
#
#   browsers/helium/macos/build.sh [tag] [--install]
#
# What it does, in order:
#   1. Preflight: arm64, full Xcode 26 selected (not just the Command Line Tools),
#      Metal toolchain, Homebrew deps, and enough free disk in $HELIUM_MACOS_DIR.
#   2. Clones imputnet/helium-macos at <tag> (default 0.23.3.1) with its helium-chromium submodule.
#   3. Copies our three patches into patches/local/ and appends them to helium-macos's
#      patches/series in the same order the Linux pipeline uses:
#        local/widevine-default-on.patch, local/video-pop-out.patch, local/compact-toolbar.patch (last).
#      helium-macos's build.sh applies helium-chromium's series and then this series with
#      utils/patches.py, so ours land after Helium's own patches and before domain substitution,
#      like helium-linux. (Checked for 0.23.3.1: helium-macos's only platform patch touches
#      third_party/sparkle, none of our files; helium-chromium 5c9af81 and Chromium 159.0.8154.107
#      are the same as the Linux tree, where all three patches apply.)
#   4. Runs upstream ./build.sh (prepared Chromium archives, release config, PGO profile)
#      under caffeinate. Unsigned builds are ad-hoc signed; the .dmg lands in build/.
#   5. --install: copies Helium.app from the .dmg to /Applications (an existing one is moved
#      to ~/Applications/Helium-previous-<date>.app, never deleted).
#
# Env:
#   HELIUM_MACOS_DIR   work folder (default ~/builds/helium-macos); point it at an external
#                      APFS volume when the internal disk is short, e.g. /Volumes/Build/helium-macos
#   MIN_FREE_GB        preflight floor (default 130: ~35 GB source after unpack and patches,
#                      ~60-80 GB out/Default for a release build, plus the .dmg and headroom)
#
# Run it in the background and follow the log:
#   nohup bash build.sh 0.23.3.1 --install > ~/helium-macos-build.log 2>&1 &
#   tail -f ~/helium-macos-build.log
set -euo pipefail

tag=0.23.3.1
install=0
for a in "$@"; do
  case "$a" in
    --install) install=1 ;;
    -*) echo "usage: $0 [tag] [--install]" >&2; exit 2 ;;
    *) tag=$a ;;
  esac
done

here=$(cd "$(dirname "$0")" && pwd)
patches=$(cd "$here/.." && pwd)
work=${HELIUM_MACOS_DIR:-$HOME/builds/helium-macos}
min_free=${MIN_FREE_GB:-130}
ours=(widevine-default-on.patch video-pop-out.patch compact-toolbar.patch)
say() { echo "helium-macos $(date +%T): $*"; }
die() { say "BLOCKED: $*"; exit 1; }

# 1. Preflight
[ "$(uname -s)/$(uname -m)" = Darwin/arm64 ] || die "needs an Apple Silicon Mac (got $(uname -s)/$(uname -m))"
dev=$(xcode-select -p 2>/dev/null || true)
case "$dev" in
  */CommandLineTools|"") die "full Xcode 26 is required (xcode-select -p is '$dev'). Install Xcode from the App Store, then: sudo xcode-select -s /Applications/Xcode.app/Contents/Developer && sudo xcodebuild -license accept" ;;
esac
xv=$(xcodebuild -version 2>/dev/null | awk 'NR==1{print $2}')
[ "${xv%%.*}" -ge 26 ] 2>/dev/null || die "Xcode 26 or newer is required (found '${xv:-none}')"
xcrun -f metal >/dev/null 2>&1 || { say "downloading the Metal toolchain"; xcodebuild -downloadComponent MetalToolchain; }
command -v brew >/dev/null || die "Homebrew is required"
for f in python@3.13 wget zstd coreutils readline quilt; do brew list --formula "$f" >/dev/null 2>&1 || brew install "$f"; done
brew unlink binutils >/dev/null 2>&1 || true
py=$(brew --prefix python@3.13)/bin/python3.13
"$py" -c 'import requests, PIL' 2>/dev/null || "$py" -m pip install --break-system-packages requests pillow
export PATH="$(brew --prefix python@3.13)/libexec/bin:$(brew --prefix coreutils)/libexec/gnubin:$PATH"
mkdir -p "$work"
free=$(df -g "$work" | awk 'NR==2{print $4}')
[ "$free" -ge "$min_free" ] || die "$work has $free GB free; the build needs about $min_free GB (set HELIUM_MACOS_DIR to an external APFS volume, or MIN_FREE_GB to override)"
for p in "${ours[@]}"; do [ -f "$patches/$p" ] || die "missing $patches/$p"; done

# 2. Source
cd "$work"
if [ ! -d helium-macos/.git ]; then
  say "clone imputnet/helium-macos"
  git clone -q https://github.com/imputnet/helium-macos.git
fi
cd helium-macos
git fetch -q --tags origin
git reset -q --hard
git checkout -q "refs/tags/$tag"
git submodule update -q --init --recursive
say "helium-macos $tag, Chromium $(cat helium-chromium/chromium_version.txt), helium-chromium $(git -C helium-chromium rev-parse --short HEAD)"

# 3. Our patches, last in the platform series
mkdir -p patches/local
for p in "${ours[@]}"; do
  cp "$patches/$p" "patches/local/$p"
  grep -qxF "local/$p" patches/series || echo "local/$p" >> patches/series
done
say "series tail: $(tail -3 patches/series | tr '\n' ' ')"

# A failed run must not leave a half-patched tree (upstream: remove build/src after a failure past download)
if [ -d build/src ] && [ ! -f "build/.helium-ok-$tag" ]; then
  say "removing an unfinished build/src from an earlier run (the download cache is kept)"
  rm -rf build/src
fi

# 4. Build
say "build start (expect several hours on an M-series MacBook)"
caffeinate -dimsu ./build.sh -d arm64
touch "build/.helium-ok-$tag"
dmg=$(ls -t build/*.dmg | head -1)
say "done: $dmg"

# 5. Install
if [ "$install" = 1 ]; then
  mnt=$(mktemp -d)
  hdiutil attach -nobrowse -readonly -mountpoint "$mnt" "$dmg" >/dev/null
  if [ -d /Applications/Helium.app ]; then
    mkdir -p "$HOME/Applications"
    mv /Applications/Helium.app "$HOME/Applications/Helium-previous-$(date +%Y%m%d-%H%M).app"
  fi
  ditto "$mnt/Helium.app" /Applications/Helium.app
  hdiutil detach "$mnt" >/dev/null
  xattr -dr com.apple.quarantine /Applications/Helium.app 2>/dev/null || true
  say "installed /Applications/Helium.app ($tag, patched)"
fi
