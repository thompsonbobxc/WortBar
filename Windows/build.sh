#!/bin/zsh
# Builds WortBar for Windows on this Mac.
#
#   ./build.sh                     build WortBar-Setup-<version>.exe (in ~/Library/Caches/WortBar-win/dist)
#   ./build.sh --test              run the logic tests (needs internet), then build
#   ./build.sh --run               run the Windows app here on the Mac, to try changes quickly
#   ./build.sh --release 1.1.0     set the version and build
#   ./build.sh --release 1.1.0 --publish
#                                  …and commit, push and publish it on GitHub as release win-v1.1.0
#
# Needs: Homebrew's node and makensis (brew install node makensis) and, for --publish, the GitHub CLI (gh).
# Windows releases are published with --latest=false, so the Mac app's updates are not affected.
set -e
cd "${0:A:h}"
export PATH="/opt/homebrew/bin:$PATH"

CACHE="$HOME/Library/Caches/WortBar-win"
OUT="$CACHE/dist"
REPO="thompsonbobxc/WortBar"
RELEASE=""; PUBLISH=0; TEST=0; RUN=0
while (( $# )); do
  case "$1" in
    --release) RELEASE="$2"; shift ;;
    --publish) PUBLISH=1 ;;
    --test) TEST=1 ;;
    --run) RUN=1 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
  shift
done

# node_modules lives outside iCloud (Documents is synced); the project only has a link to it.
mkdir -p "$CACHE/node_modules"
[[ -L node_modules ]] || { rm -rf node_modules; ln -s "$CACHE/node_modules" node_modules; }
[[ -d node_modules/electron ]] || npm install

# Word & phrase of the day: export the lists from the Mac app's Swift files, so both apps match.
SWIFT=(../Sources/DailyContent.swift ../Sources/DailyWords1.swift ../Sources/DailyWords2.swift ../Sources/DailyWords3.swift ../Sources/DailyPhrases.swift)
if [[ ! -f data/daily.js || -n "$(find $SWIFT -newer data/daily.js 2>/dev/null)" ]]; then
  echo "Exporting word & phrase lists from the Mac app…"
  TMP=$(mktemp -d)
  cat > "$TMP/main.swift" <<'EOF'
import Foundation
struct W: Encodable { let article: String?; let word: String; let forms: String; let kind: String; let english: String; let example: String; let exampleEnglish: String; let lookupText: String }
struct P: Encodable { let german: String; let english: String; let note: String }
struct All: Encodable { let words: [W]; let phrases: [P] }
let all = All(words: Daily.words.map { W(article: $0.article, word: $0.word, forms: $0.forms, kind: $0.kind, english: $0.english, example: $0.example, exampleEnglish: $0.exampleEnglish, lookupText: $0.lookupText) },
              phrases: Daily.phrases.map { P(german: $0.german, english: $0.english, note: $0.note) })
FileManager.default.createFile(atPath: CommandLine.arguments[1], contents: try! JSONEncoder().encode(all))
EOF
  swiftc -O -o "$TMP/export" $SWIFT "$TMP/main.swift"
  "$TMP/export" data/daily.json
  node -e '
    const fs = require("fs"); const d = fs.readFileSync("data/daily.json", "utf8");
    fs.writeFileSync("data/daily.js", "// Word & phrase of the day lists, exported from the Mac app (Sources/DailyWords*.swift, DailyPhrases.swift).\n// Regenerate with ./build.sh, never edit by hand.\nglobalThis.WB_DAILY = " + d + ";\n");'
  rm -rf "$TMP"
fi

# Opposites (das Gegenteil): the same list as the Mac app.
if [[ ! -f data/opposites.js || ../Sources/OppositePairs.swift -nt data/opposites.js ]]; then
  node -e '
    const fs = require("fs"); const text = fs.readFileSync("../Sources/OppositePairs.swift", "utf8").split("\"\"\"")[1];
    const lines = text.split("\n").map((l) => l.trim()).filter(Boolean);
    if (lines.length < 100) throw new Error("opposites list not found");
    fs.writeFileSync("data/opposites.js", "// German opposites, exported from the Mac app (Sources/OppositePairs.swift).\n// Regenerate with ./build.sh, never edit by hand.\nglobalThis.WB_OPPOSITES = " + JSON.stringify(lines, null, 1) + ";\n");'
fi

if (( RUN )); then exec npx electron .; fi
if (( TEST )); then node test/core.test.js; fi

if [[ -n "$RELEASE" ]]; then
  [[ "$RELEASE" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Use a version like 1.1.0"; exit 1; }
  if (( PUBLISH )); then
    command -v gh >/dev/null || { echo "Install the GitHub CLI first: brew install gh"; exit 1; }
    gh auth status >/dev/null 2>&1 || { echo "Sign in to GitHub first: gh auth login"; exit 1; }
    if gh release view "win-v$RELEASE" --repo "$REPO" >/dev/null 2>&1; then
      echo "Release win-v$RELEASE already exists on GitHub. Use a higher version number."; exit 1
    fi
  fi
  npm version "$RELEASE" --no-git-tag-version --allow-same-version >/dev/null
fi
VERSION=$(node -p 'require("./package.json").version')

# The NSIS tool electron-builder downloads is Intel-only; on Apple silicon without Rosetta use Homebrew's.
for d in "$HOME"/Library/Caches/electron-builder/nsis-*/*/mac(N); do
  if [[ -f "$d/makensis" && ! -f "$d/makensis.intel" ]] && ! arch -arm64 "$d/makensis" -VERSION >/dev/null 2>&1; then
    mv "$d/makensis" "$d/makensis.intel"
    printf '#!/bin/sh\n# Apple-silicon Macs without Rosetta: use the native NSIS from Homebrew.\nunset NSISDIR\nexec /opt/homebrew/bin/makensis "$@"\n' > "$d/makensis"
    chmod +x "$d/makensis"
  fi
done

rm -rf "$OUT"
build() { npx electron-builder --win --x64 --config.directories.output="$OUT" 2>&1 | grep -vE '^\s+at |node modules|traversal'; }
build
if [[ ! -f "$OUT/WortBar-Setup-$VERSION.exe" ]] && grep -q "makensis" <<<"$(ls "$HOME"/Library/Caches/electron-builder/ 2>/dev/null)"; then
  build   # first build downloads NSIS; the line above patches it, so build once more
fi
EXE="$OUT/WortBar-Setup-$VERSION.exe"
[[ -f "$EXE" ]] || { echo "Build failed."; exit 1; }
echo "Built $EXE ($(du -h "$EXE" | cut -f1))"

if (( PUBLISH )); then
  git add -A .
  git diff --cached --quiet || git commit -q -m "WortBar for Windows $VERSION"
  git push -q origin HEAD
  gh release create "win-v$VERSION" "$EXE" --repo "$REPO" --latest=false \
    --title "WortBar for Windows $VERSION" \
    --notes "Download **WortBar-Setup-$VERSION.exe** below and run it. Windows may say it protected your PC: click **More info → Run anyway** (WortBar isn't registered with Microsoft). WortBar then lives next to the clock; open it with **Ctrl+Alt+W**. Installed copies update themselves."
  echo "Published: https://github.com/$REPO/releases/tag/win-v$VERSION"
elif [[ -n "$RELEASE" ]]; then
  open -R "$EXE"
fi
