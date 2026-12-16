#!/bin/zsh
# Builds WortBar.app with only the Xcode Command Line Tools (full Xcode not required).
# Build output goes to ~/Library/Caches/WortBar-build, outside iCloud-synced Documents,
# so iCloud doesn't upload build files or create "WortBar 2.app" conflict copies.
#
#   ./build.sh                          build only
#   ./build.sh --install                build, copy to /Applications and launch
#   ./build.sh --set-repo NAME/WortBar  set the GitHub repository the app checks for updates
#   ./build.sh --release 1.2            set the version to 1.2, build, and make WortBar-1.2.zip
#                                       to attach to a GitHub release (add --install to also install it)
#   ./build.sh --release 1.2 --publish  …and also commit, push and publish the GitHub release
#                                       (needs the GitHub CLI: brew install gh, then gh auth login)
set -euo pipefail
cd "$(dirname "$0")"

PLIST=Resources/Info.plist
PB=/usr/libexec/PlistBuddy
OUT="$HOME/Library/Caches/WortBar-build"

plist_get() { $PB -c "Print :$1" "$PLIST" 2>/dev/null || true; }
plist_set() { $PB -c "Set :$1 $2" "$PLIST" 2>/dev/null || $PB -c "Add :$1 string $2" "$PLIST"; }

INSTALL=0
PUBLISH=0
RELEASE=""
GH=$(command -v gh || echo /opt/homebrew/bin/gh)
while (( $# )); do
  case "$1" in
    --install) INSTALL=1 ;;
    --publish) PUBLISH=1 ;;
    --set-repo)
      [[ "${2:-}" == */* ]] || { echo "Usage: ./build.sh --set-repo YOUR-GITHUB-NAME/WortBar"; exit 1; }
      plist_set WortBarGitHubRepo "$2"
      echo "Update checks will use github.com/$2"
      exit 0 ;;
    --release)
      [[ "${2:-}" =~ '^[0-9]+(\.[0-9]+)*$' ]] || { echo "Usage: ./build.sh --release 1.2"; exit 1; }
      RELEASE="$2"; shift ;;
    *) echo "Unknown option: $1"; exit 1 ;;
  esac
  shift
done

if (( PUBLISH )); then
  [[ -n "$RELEASE" ]] || { echo "--publish needs a version: ./build.sh --release 1.2 --publish"; exit 1; }
  [[ -x "$GH" ]] || { echo "Install the GitHub CLI first: brew install gh"; exit 1; }
  "$GH" auth status >/dev/null 2>&1 || { echo "Sign in to GitHub first: gh auth login"; exit 1; }
  if "$GH" release view "v$RELEASE" --repo "$(plist_get WortBarGitHubRepo)" >/dev/null 2>&1; then
    echo "Release v$RELEASE already exists on GitHub. Use a higher version number."; exit 1
  fi
fi

if [[ -n "$RELEASE" ]]; then
  if [[ -z "$(plist_get WortBarGitHubRepo)" ]]; then
    echo "Set your GitHub repository first:  ./build.sh --set-repo YOUR-GITHUB-NAME/WortBar"
    exit 1
  fi
  BUILD_NUMBER=$(( $(plist_get CFBundleVersion) + 1 ))
  plist_set CFBundleShortVersionString "$RELEASE"
  plist_set CFBundleVersion "$BUILD_NUMBER"
  echo "Version $RELEASE (build $BUILD_NUMBER)"
fi

swift build -c release --scratch-path "$OUT/swiftpm"
APP="$OUT/WortBar.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build -c release --scratch-path "$OUT/swiftpm" --show-bin-path)/WortBar" "$APP/Contents/MacOS/WortBar"
cp "$PLIST" "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
xattr -cr "$APP"                     # strip Finder/quarantine metadata, which codesign rejects
codesign --force --sign - "$APP"     # ad-hoc signature so macOS will launch it
echo "Built $APP"

if [[ -n "$RELEASE" ]]; then
  ZIP="$OUT/WortBar-$RELEASE.zip"
  rm -f "$ZIP"
  ditto -c -k --keepParent "$APP" "$ZIP"   # ditto keeps the app's signature intact
  REPO=$(plist_get WortBarGitHubRepo)
  echo
  echo "Release zip: $ZIP"
  echo "SHA-256:     $(shasum -a 256 "$ZIP" | cut -d' ' -f1)"
  echo
  echo "Next: commit and push, then open https://github.com/$REPO/releases/new"
  echo "  tag: v$RELEASE   title: WortBar $RELEASE   and attach the zip above."
  if (( PUBLISH )); then
    git add -A
    git diff --cached --quiet || git commit -q -m "WortBar $RELEASE"
    git push -q origin HEAD
    "$GH" release create "v$RELEASE" "$ZIP" --repo "$REPO" --title "WortBar $RELEASE" --generate-notes
    echo "Published: https://github.com/$REPO/releases/tag/v$RELEASE"
  else
    [[ -n "${WORTBAR_NO_REVEAL:-}" ]] || open -R "$ZIP"   # show the zip in Finder
  fi
fi

if (( INSTALL )); then
  pkill -x WortBar 2>/dev/null || true
  sleep 1                            # let the old copy quit before relaunching
  rm -rf /Applications/WortBar.app
  cp -R "$APP" /Applications/
  open /Applications/WortBar.app
  echo "Installed to /Applications and launched."
fi
