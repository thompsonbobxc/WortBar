# WortBar: a German lookup app for the macOS menu bar (and Windows)

A menu bar app (book icon next to Wi-Fi and the clock) for quick translations, with German grammar shown for each word.

**On Windows?** See [WortBar for Windows](#wortbar-for-windows) below.

**Three ways to open it.** If your menu bar is full, macOS hides extra icons behind the notch, so you may not see the icon:
1. Press **⌃⌥W** (Control-Option-W) from anywhere. Press it again to close.
2. Open **WortBar** from Spotlight (⌘Space, type *WortBar*) or from Applications.
3. Click the book icon in the menu bar, if you can see it.

The panel closes when you press **Esc** or click anywhere else.

To free up menu bar space, hold **⌘** and drag icons you don't need out of the menu bar, or turn some off in their apps' settings (iStat Menus has a lot of them).

- **Input box** for a word or phrase, with **Translation** below. It translates as you type, or when you press Return.
- **Other meanings** in both languages: the translations first, and below them similar words in the language you looked up (*einstellen*: set, adjust, hire… / anpassen, beenden…).
- **Gegenteil (opposite)** for words that have a useful one: *faul ↔ fleißig*, *der Krieg ↔ der Frieden*. Click an opposite to look it up. Common textbook pairs are built in (`Sources/OppositePairs.swift`, one line per pair); further ones come from Wiktionary.
- **Copy** and **Dictionary** buttons on both boxes. Dictionary shows definitions, synonyms and antonyms, with links to Dictionary.app, DWDS, Duden, Wiktionary, Merriam-Webster and others.
- **German nouns** show their article in colour (**der** blue, **die** red, **das** green) and their plural. **Cases** opens the full declension table (Nom/Gen/Dat/Akk, singular and plural).
- **German verbs** show their principal parts (*ging · ist gegangen*). **Tenses** opens the conjugations: Präsens, Präteritum, Perfekt, Plusquamperfekt, Futur I/II, Konjunktiv I/II, würde-form, Imperativ. Separable verbs (*fange … an*) are handled.
- **Adjectives** show their comparative and superlative forms.
- **Every verb form is named:** a single word like *ging* shows **Präteritum**, *gemeint* shows **Partizip II** (as in *hat gemeint*) and *meinen* shows **Infinitiv**. **Tenses** opens on the matching tense; for a participle that is the Perfekt.
- **Tense detection:** for a verb phrase, WortBar names the tense, the person and the main verb, with the English meaning. For example, *hatte geplant* shows **planen · Plusquamperfekt · ich, er/sie/es · "I had planned"**. Helper verbs (*haben*, *sein*, *werden*) and modal verbs are recognised as helpers, not shown as the main verb. It also covers Perfekt, Futur I/II, Konjunktiv II (Perfekt), the würde-form, modal verbs (*kann schwimmen*), separable verbs (*fange … an*) and the passive (*wird geplant*, *ist geplant*). **Tenses** opens on the detected tense.
- **Word & phrase of the day:** a German word (with article, plural or verb forms, and an example sentence) and a German phrase or idiom with its English meaning. It pops up the first time you use your Mac each day: at login, on waking it, or on unlocking the screen. Click **Dismiss** (or press Return or Esc) to close it, or **Look up** to open the word or phrase in WortBar. To see it again, click the **☀︎ sun** button next to the gear. The lists are built in (1,025 words, mostly B1/B2 level, and 385 common phrases and idioms), so this works offline and the words don't repeat for almost three years.
- **Spelling help:** if a word isn't found (e.g. *geplannt*), WortBar suggests the closest real word, and **Fix** corrects it in the input box.
- Inflected forms are traced back to the dictionary form, so *ging* gives *gehen* and *Häuser* gives *das Haus*.
- Languages: auto-detect plus 15 others; ⇄ swaps them. Your choice is remembered.

All data sources are free and need no API key or account:

| What | Source |
|---|---|
| Translation | Google Translate web endpoint (`translate.googleapis.com`, `client=gtx`). If Google fails, it falls back to MyMemory. |
| Articles, declension, verb forms, German meanings | de.wiktionary.org API |
| German synonyms | OpenThesaurus.de API |
| Example sentences (words and short phrases) | Tatoeba.org API (CC BY 2.0 FR) |
| English definitions and synonyms | dictionaryapi.dev |
| Other languages' definitions | en.wiktionary.org REST API |

> The Google endpoint is unofficial. It's fine for personal use, but Google could rate-limit or change it. If that happens, the app switches to MyMemory without you doing anything (free, roughly 5,000 words/day).

---

## Installing WortBar from GitHub

This is all you need to *use* WortBar. Building it yourself (below) is only for changing the code.

1. Open the WortBar releases page, **[github.com/thompsonbobxc/WortBar/releases](https://github.com/thompsonbobxc/WortBar/releases)**, and under the newest release download **WortBar-x.y.zip**.
2. Double-click the zip to unzip it, then drag **WortBar** into your **Applications** folder.
3. Open WortBar. **The first time only**, macOS says it can't check the app for malicious software, because WortBar isn't registered with Apple. Click **Done** (not *Move to Trash*), then go to **System Settings → Privacy & Security**, scroll down to *"WortBar" was blocked…* and click **Open Anyway**.
4. Press **⌃⌥W** to open the lookup panel.
5. Optional: to get the word of the day each morning, add WortBar under **System Settings → General → Login Items → +**.

**Updates:** when a new version is on GitHub, an **Update to x.y** button appears at the bottom of the panel. Click it and WortBar downloads, checks and installs the update, then restarts. You won't see the macOS warning again. You can also check from the **⚙︎ gear** menu → **Check for updates**.

**Requirements:** macOS 13 (Ventura) or newer, on an Apple-silicon Mac (M1 or later).

**Google Sheet:** optional. If you want your own word list, follow *Saving lookups to Google Sheets* below with your own spreadsheet. Lookups are never sent to anyone else's sheet.

---

## WortBar for Windows

The same app for Windows 10 and 11: it lives in the system tray next to the clock and has the same features (articles, cases, tenses with English meanings, example sentences, dictionary, word & phrase of the day, Google Sheet).

### Installing (for classmates)

1. Open **[github.com/thompsonbobxc/WortBar/releases](https://github.com/thompsonbobxc/WortBar/releases)** and find the newest release called **WortBar for Windows**. (Releases without "for Windows" are the Mac version.)
2. Under *Assets*, download **WortBar-Setup-x.y.z.exe** (about 120 MB) and run it.
3. Windows will probably say **"Windows protected your PC"**, because WortBar isn't registered with Microsoft. Click **More info → Run anyway**. This happens only on the first install.
4. WortBar installs for your user account (no administrator password needed) and opens. Its book icon is next to the clock; if you don't see it, click the **^** arrow there, and drag the icon onto the taskbar to keep it visible.
5. Open WortBar from anywhere with **Ctrl+Alt+W**. **Esc** or clicking elsewhere closes it.

WortBar starts with Windows, so the word of the day pops up each morning; turn that off under ⚙ **Settings** or by right-clicking the tray icon. To remove WortBar, use **Settings → Apps → Installed apps → WortBar → Uninstall**.

**Updates:** when a new Windows version is published, an **Update to x.y.z** button appears at the bottom of the panel (and in the tray icon's menu). One click downloads it, checks it against the checksum GitHub publishes, installs it and restarts WortBar.

### Building and releasing (on the Mac)

The Windows version is in the `Windows` folder: an [Electron](https://www.electronjs.org) app (HTML and JavaScript) whose logic is a port of the Mac app's Swift code. It is built on this Mac; no Windows PC is needed.

- One-time setup: `brew install node makensis` (the GitHub CLI is already set up).
- Try it on the Mac (it runs here too, as a window): `./build.sh --run`
- Run the logic tests (needs internet): `node test/core.test.js`
- Build and publish a new version (use a higher number each time):

```bash
cd Windows && ./build.sh --release 1.0.1 --publish
```

That builds `WortBar-Setup-1.0.1.exe`, commits and pushes, and publishes GitHub release **win-v1.0.1** marked *not latest*, so the Mac app's update check (which looks at the latest release) is unaffected. Installed Windows copies find it within six hours.

Notes:
- The word & phrase of the day lists are exported from the Mac app's `Sources/DailyWords*.swift` and `DailyPhrases.swift` on each build, so both apps show the same word on the same day.
- `node_modules` is kept in `~/Library/Caches/WortBar-win` (the project has a link to it) so iCloud doesn't sync it, and the installer is built into `~/Library/Caches/WortBar-win/dist`.
- The Windows app reads Wiktionary pages through the page cache (`index.php?action=raw`) rather than the API, which rate-limits busy users.
- It is not code-signed; signing would need a paid Windows code-signing certificate and would remove the "Windows protected your PC" step.

---

## Option A: Build without Xcode (recommended, works now)

The Apple **Command Line Tools** are all you need, and this Mac already has them (Swift 6.1). To install them on another Mac: `xcode-select --install`.

1. Open Terminal in this `WortBar` folder.
2. Build, install to /Applications and launch:

```bash
./build.sh --install
```

3. Press **⌃⌥W** or click the **book icon** in the menu bar.

Run `./build.sh` without `--install` to only build the app. Build files go to `~/Library/Caches/WortBar-build`, outside iCloud-synced Documents.

**Start at login:** System Settings → General → Login Items → **+** → choose `/Applications/WortBar.app`.

**Quit:** open the panel and click **Quit**.

**After changing code:** run `./build.sh --install` again. It closes the old copy first.

---

## Option B: Develop in Xcode

1. Install **Xcode** from the Mac App Store (free, about 10 GB). Open it once so it can install its components, then run:

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
```

2. **File → New → Project… → macOS → App**.
   - Product Name: `WortBar`
   - Interface: **SwiftUI**, Language: **Swift**, Storage: None
3. In the new project, delete the generated `ContentView.swift` and `WortBarApp.swift` (choose *Move to Trash*).
4. Drag every file from `Sources/` into the project navigator. Tick **Copy items if needed** and make sure the WortBar target is ticked.
5. Select the project (blue icon) → **WortBar** target:
   - **General** → Minimum Deployments: **macOS 13.0** or later.
   - **Info** → hover any row → **+** → add **Application is agent (UIElement)** = **YES**. This hides the Dock icon.
   - **Signing & Capabilities** → **App Sandbox** → tick **Outgoing Connections (Client)**. Without this, every lookup will fail.
   - Signing team: your personal Apple ID is fine (or "Sign to Run Locally").
6. Press **⌘R**. The panel opens at the top-right of the screen.
7. To get a standalone app: **Product → Archive → Distribute App → Custom → Copy App**, then put `WortBar.app` in /Applications.

*Quicker alternative:* run `open Package.swift` in this folder. Xcode opens the Swift package directly, and ⌘R runs it with nothing to set up. Use Option A or the project above when you want a proper `.app`.

---

## Publishing on GitHub and releasing updates

The project is already a git repository. Its git data is kept in `~/Library/Application Support/WortBar-git` instead of in this folder, because iCloud (which syncs Documents) can corrupt git's files. The `.git` file in this folder just points there.

### First time

This is already set up for **github.com/thompsonbobxc/WortBar**:

- The GitHub CLI is installed (`brew install gh`) and signed in (`gh auth login`).
- The repository's remote is `https://github.com/thompsonbobxc/WortBar.git`.
- The update check uses that repository. To use another one, run `./build.sh --set-repo NAME/WortBar`.

The repository was created public with `gh repo create thompsonbobxc/WortBar --public`. It must stay public: then classmates can download without an account, and the update check works without signing in.

### Each release

One command sets the version, builds the app, commits and pushes the code, and publishes the GitHub release with the zip attached. It also updates your own copy in Applications:

```bash
./build.sh --release 1.2 --publish --install
```

Use a version number higher than the last one (1.2, 1.3, … or 2.0). This needs the GitHub CLI, signed in once with `gh auth login`.

Without `--publish`, `build.sh --release 1.2` only makes `WortBar-1.2.zip` (in `~/Library/Caches/WortBar-build`). You can then commit, push and attach it to a release by hand under **Releases → Draft a new release**, with the tag `v1.2`.

Everyone's WortBar finds the new version within six hours, or straight away when they click **Check for updates**.

**How updates stay safe:** WortBar only installs a zip from your repository's newest release. The zip must match the SHA-256 checksum that GitHub publishes for it, contain WortBar with the release's version number, and have an intact code signature. Otherwise nothing is installed. If anything goes wrong while the new app is swapped in, the old one is put back.

**Optional, removes the first-time warning:** join the Apple Developer Program ($99/year). Then sign the app with a *Developer ID* certificate and have Apple notarize each release. After that, macOS opens WortBar with no warning at all.

---

## Saving lookups to Google Sheets

Click **Send to Google Sheet** (or press **⌘S**) to add the current lookup, a word or a whole sentence, to the **"words i had to look up"** tab of your word-list spreadsheet. Nothing is saved unless you click it. Each row records:

| First looked up | Search | From | Translation | To | German | Article | Word type | Grammar | Times looked up | Last looked up |
|---|---|---|---|---|---|---|---|---|---|---|
| 12/12/2026 | house | English | Haus | German | Haus | das | noun | das Haus (pl. die Häuser) | 1 | 12/12/2026 |

- **Only when you click Send.** The button turns green (*Sent to Google Sheet*) once the row is saved, and resets when you look up something new.
- **Repeats are counted.** Sending the same search again adds 1 to *Times looked up* instead of adding another row.
- **Your existing columns are safe.** If the tab already has columns with these names, they're reused. Any missing columns are added after your last one, and nothing else in the tab is changed.
- **Works offline.** If a send fails because there's no internet, the lookup is queued and sent the next time you open WortBar.

### Why a share link isn't enough

A share link lets people open the sheet in a browser, but apps can't write through it. The easiest way to let WortBar write is a small **Apps Script** that lives inside your spreadsheet: you paste it in once, and it runs under your own Google account. You don't need a Google Cloud project or an API key, and WortBar never sees your Google password.

### One-time setup (about 5 minutes)

1. Open the spreadsheet in your browser.
2. Click **Extensions → Apps Script**. A code editor opens in a new tab.
3. Delete what's in `Code.gs`. Paste in the whole of [`GoogleSheet/WortBar.gs`](GoogleSheet/WortBar.gs) from this folder.
   - Rows go into a tab called **words i had to look up**, which is created if it doesn't exist. To use another tab, change `SHEET_NAME` near the top.
   - Only if you made the script at script.google.com instead of from the sheet: put the spreadsheet's ID (the long part of its address, `…/spreadsheets/d/THIS-PART/edit`) into `SPREADSHEET_ID`.
4. On the line `const TOKEN = 'CHANGE-ME';`, replace `CHANGE-ME` with any secret text you like, e.g. `fisch-tasse-42`. Click the **Save** icon.
5. Click **Deploy → New deployment**. Click the gear next to *Select type* and choose **Web app**:
   - Description: `WortBar`
   - Execute as: **Me**
   - Who has access: **Anyone**. WortBar can't sign in to Google, so this is required. Only someone who has both the long URL and your token can add rows.
   - If your Google is in German, these are **Bereitstellen → Neue Bereitstellung → Web-App**, *Ausführen als:* **Ich**, and *Zugriff:* **Jeder**. Don't pick *Jeder mit Google-Konto*: that one makes WortBar get a sign-in page.
6. Click **Deploy** and then **Authorize access**. Choose your Google account.
   - Google shows *"Google hasn't verified this app"*, because it's your own script. Click **Advanced → Go to WortBar (unsafe)** → **Allow**. This lets the script edit your spreadsheets.
7. Copy the **Web app URL**. It looks like `https://script.google.com/macros/s/AKfy…/exec`.
8. In WortBar, open the panel (⌃⌥W) and click the **⚙︎ gear** at the bottom right:
   - Paste the URL into **Web app URL**.
   - Type the same secret into **Secret token**.
   - Click **Test connection**. It should say *Connected: saving to "words i had to look up"*. It also fills in **Spreadsheet link**, so the **Open sheet** button opens your sheet.

Look up a word and click **Send to Google Sheet**. It will appear in the sheet within a few seconds.

**If you change the script later:** use **Deploy → Manage deployments → ✏️ edit → Version: New version → Deploy**. This keeps the same URL. If you choose *New deployment* instead, you get a new URL and must paste it into WortBar again.

**Troubleshooting:**
- *"Google says access denied (403)"* or *"Google asked for sign-in"*: the deployment at the URL you pasted isn't open to **Anyone**. To fix it:
  1. In Apps Script, click **Deploy → Manage deployments** (*Bereitstellen → Bereitstellungen verwalten*).
  2. Select the WortBar deployment and click the ✏️ pencil.
  3. Set **Who has access** to **Anyone** (*Zugriff: **Jeder***), *not* "Anyone with Google account" (*Jeder mit Google-Konto*).
  4. Set **Version** to **New version**, then click **Deploy**. The change only takes effect after you deploy.
  5. Copy the **Web app URL** shown there and paste it into WortBar's gear menu again, in case it differs from the one you had. Then click **Test connection**.
  - If **Anyone** isn't in the list, the account may be a school or work Google Workspace that blocks public scripts. Use a personal Gmail account to own the script.
- *"Wrong token"*: the token in WortBar must exactly match `TOKEN` in the script.
- *"Got a Google sign-in page"*: the deployment's access isn't set to **Anyone**.
- *"Offline: N waiting to save"*: there's no internet. Those lookups are sent automatically next time.

---

## Project layout

(The Windows version is in `Windows/`: `main.js` tray/windows/updates, `src/core.js` the ported logic, `src/app.js` the panel, `src/daily.*` the word of the day, `build.sh` build and release.)

```
WortBar/
├── Package.swift                 Swift package (macOS 13+)
├── build.sh                      builds/installs WortBar.app
├── GoogleSheet/WortBar.gs        Apps Script to paste into the spreadsheet
├── Tools/make_icon.swift         draws the app icon → Resources/AppIcon.icns
├── Resources/Info.plist          bundle info (LSUIElement = menu-bar only)
├── Resources/AppIcon.icns        app icon (open book)
└── Sources/
    ├── WortBarApp.swift          app entry: menu bar icon, floating panel, ⌃⌥W shortcut
    ├── ContentView.swift         main panel: language bar, input/output boxes, copy
    ├── GrammarViews.swift        noun/verb/adjective rows, Cases & Tenses popovers, dictionary popover
    ├── LookupModel.swift         state, debounced translation, finds German words to analyse
    ├── TranslationService.swift  Google Translate (+ MyMemory fallback)
    ├── GermanGrammar.swift       Wiktionary fetching and wikitext parsing
    ├── Conjugator.swift          builds tense tables from Wiktionary principal parts
    ├── TenseDetector.swift       finds tense, person and main verb in a phrase (hatte geplant → planen, Plusquamperfekt)
    ├── EnglishGloss.swift        English meaning of each tense (I would have planned)
    ├── DictionaryService.swift   definitions/synonyms (EN, DE, other languages)
    ├── DailyContent.swift        built-in word and phrase lists, picks today's pair
    ├── DailyView.swift           the word & phrase of the day window
    ├── DailyWords1-3.swift       the 1,025 word-of-the-day entries
    ├── DailyPhrases.swift        the 385 phrase-of-the-day entries
    ├── OppositePairs.swift       built-in list of opposites (also used by the Windows app)
    ├── Opposites.swift           finds the opposite of a looked-up word
    ├── Updater.swift             checks GitHub releases and installs updates
    ├── SheetLogger.swift         sends lookups to the Google Sheet (with offline queue)
    ├── SheetSettingsView.swift   gear-menu settings for the sheet
    └── Net.swift                 HTTP helper + language list
```

## Notes and limits

- Grammar is shown for the German side of each lookup, whether that's the input or the translation, for up to 6 words of a phrase. Common little words (articles, pronouns, prepositions) are skipped.
- Verb tables use Wiktionary's irregular principal parts. The remaining forms are generated by rule, so a rare irregular form could occasionally be off.
- To change the shortcut, edit `kVK_ANSI_W` and `controlKey | optionKey` in `WortBarApp.swift`.
- Possible next features: saved favourites, and speech output via `AVSpeechSynthesizer`.
