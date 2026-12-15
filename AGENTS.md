# Vavaka — AI Agent Instructions

This file is the canonical source of instructions for AI coding assistants working in this repository.
It is intentionally tool-agnostic and can be used with Claude Code, OpenAI Codex, or any similar agent.

---

## Project overview

**Vavaka** is the data repository for the **Bahá'í Prayer App (Malagasy) — v2**, a Flutter app
targeting Android, iOS, macOS, Windows, Linux and the web. The v1 codebase was lost; this repo is the result of Phase 0 (data recovery):
prayer texts were extracted from the original APK (via ADB + apktool) and converted into structured
Markdown files grouped by category. This dataset is the source of truth for the new Flutter app.

---

## Repository layout

```
data/
  index.json              # category + prayer index loaded by the app
  <id>-<category-slug>/   # one folder per prayer category (31 categories total)
    prayers.json          # DAST-encoded prayers consumed by the app
    vavaka-NN.md          # source transcriptions in Malagasy
lib/                      # Flutter app: screens/, widgets/, data/, theme.dart (design tokens)
assets/                   # bundled fonts and the brand logo
ios/VavakaWatch/          # native SwiftUI Apple Watch app, embedded in the iOS app; bundles data/ JSON
ios/VavakaWatchWidgets/   # its watch face complications (WidgetKit extension; shares data through an App Group)
ios/VavakaWatchTests/     # its unit tests (scheme VavakaWatch, run on a watch simulator)
test/                     # widget and unit tests
scripts/normalize.py      # regenerates prayers.json / index.json from the Markdown
scripts/testflight.sh     # checks, builds and uploads the iOS and macOS apps to TestFlight (CI: main)
scripts/version.sh        # the release version: latest vX.Y.Z tag bumped by Conventional Commits since (CI tags main once RELEASE_TAGGING is on; 1.0.0 until v1 ships)
scripts/play.sh           # checks, builds and uploads the Android app bundle to a Google Play track (CI: main → internal)
scripts/store_images.sh   # renders the Google Play images from the app (store_images_test.dart) into store/play/images
store/play/               # Google Play listing: texts, images and Play Console form answers
PRIVACY.md                # privacy policy linked from Google Play; update it when the app's data handling changes
docs/releasing.md         # store and hosting setup and release steps for every platform
docs/agents/              # config for the engineering agent skills (issue tracker, labels, domain docs)
.agents/skills/           # agent skills installed via skills.sh (see skills-lock.json)
.claude/skills/           # symlinks to .agents/skills so Claude Code loads the same skills
AGENTS.md                 # this file — AI agent instructions (tool-agnostic)
CLAUDE.md                 # Claude Code proxy → points to this file
```

Folder names follow the pattern `<zero-padded-number>-<malagasy-slug>`, e.g. `01-andro-manelanelana`.
Do not rename folders or change numbering without explicit instruction.

---

## Notion workspace

The authoritative project spec and task list live in Notion. Always check these before starting any
significant piece of work — they describe the current phase, remaining tasks, and acceptance criteria.

- **Project page:** https://app.notion.com/p/36489229f0a681268a6ac0fb2a05a95d
- **Task board** (inline on that page): lists all Phase 0–5 tasks with status checkboxes

Always check the Notion task board for the current phase and open tasks before starting work.

Keep Notion task state aligned with actual project progress whenever it is meaningful to do so:

- When a task is completed and verified, update its task board entry to the appropriate done/completed status.
- When work advances enough to change the immediate next step, mark or create the next task to tackle so the board reflects the current handoff point.
- When the project timeline changes, set or adjust deadlines based on the current state of the work instead of leaving stale due dates in place.
- Add concise task notes when useful to preserve context, such as verification performed, blockers found, or assumptions behind a new deadline.
- Do not mark tasks complete speculatively. If Notion access is unavailable or the correct task/status is ambiguous, mention that in the handoff instead of guessing.

---

## Figma design file

The app design source lives in Figma:

- **Design file:** https://www.figma.com/design/AxL3CeyvK74aE1Nz5RXrvy/Vavaka-Baha%CC%81%CA%BCi%CC%81?m=auto&t=50vCbudRmcyULcRH-6

Use this file for mobile UI design work, visual references, wireframes, and implementation handoff.
When creating or updating screens, keep them editable in Figma and note meaningful design progress in
the Notion task board.

---

## Working conventions

- Always start each task in a separate Git worktree unless the user explicitly instructs otherwise.

- All source content is in Malagasy. Preserve the original text exactly; do not translate or paraphrase
  unless explicitly asked.
- Accented Malagasy characters must be preserved correctly (encoding: UTF-8).
- Do not generate placeholder or lorem-ipsum content.
- Do not add tooling or dependencies without explicit instruction.
- Install new agent skills with `npx skills add <owner/repo> --agent claude-code codex` so they land in
  `.agents/skills` (shared) and are symlinked into `.claude/skills`.
- Do not uninstall or modify anything on the physical Samsung device used for extraction.

---

## Flutter app context (for reference)

The data in this repo feeds a Flutter app with the following planned screens:

- **Home** — category list
- **CategoryDetail** — prayer list within a category
- **PrayerDetail** — reader with bookmark, share and an Aa button for the font size and font (serif or sans serif) in the app bar
- **Search** — local full-text search across all prayers
- **Settings** — theme (follow the device, light or dark) and the reader's font size and font, persisted via SharedPreferences

State management: Riverpod or Provider. Navigation: go_router.
This context is useful when deciding how to structure the JSON schema.

Web: `flutter build web --release --wasm --no-web-resources-cdn` writes a static site to `build/web`. Flutter serves
the WebAssembly build only to Chromium by default; `web/flutter_bootstrap.js` opts Safari in too
(26.2+, not tested in Flutter's CI), and other browsers get the JavaScript build. The site serves the engine
itself. It is deliberately not cross-origin isolated: Flutter's multi-threaded Wasm renderer, used
when it is, shows the previous screen for a frame after Safari's swipe back. Nor does the app force
on its accessibility tree (screen readers turn it on with Flutter's hidden "Enable accessibility"
button): keeping it built made scrolling stutter in Safari. CI deploys `main` to the
Cloudflare Pages project `vavaka` (vavaka.app) after the tests pass, and each pull request from this
repo to a preview at `pr-<number>.vavaka.pages.dev` (linked from the PR); all of it sits behind a
Cloudflare Access login (the "Vavaka" Access application, which also covers every
`*.vavaka.pages.dev` hostname) while it is in review.

On web the app marks its content as Malagasy
(`lang="mg"`), and paints the page background and `theme-color` to match the theme so browser bars
blend in (`lib/platform/page_background.dart`, plus an inline script in `web/index.html` that
paints the dark theme before Flutter starts when it is saved, or when the theme follows the device and the browser prefers dark; `test/web_page_colors_test.dart` keeps both and
`web/manifest.json` in step with `lib/theme.dart`); `test/accessibility_test.dart` checks every page against Flutter's tap-target, label
and contrast guidelines, so keep it passing when changing UI. Reminders on web only fire while the
tab is open, because browsers can't schedule notifications.

iOS Safari keeps a full-page Flutter app above its floating toolbar, since only scrolling page
content may go under it. So in iPhone and iPad browser tabs `web/flutter_bootstrap.js` runs the app embedded in
`#app`, sized to reach under the toolbar (on iPhones, to the bottom of the screen, since the
toolbar never minimizes), in a page kept scrolled by 2px.
`lib/platform/safe_area.dart` then supplies what the web engine reports as zero: the safe area,
the toolbar (so the floating tab bar stays above it while lists scroll under it) and the keyboard.
Opened from the Home Screen there is no toolbar; the status bar keeps style `default`
(`black-translucent` would draw under it too, but always with white text).

CI also runs `flutter test --platform chrome`, since the web engine lays out text differently.
The browser test runner doesn't serve bundled assets, so tests that need prayers use the
in-memory stand-in from `test/fake_prayers.dart` (`MyApp(repository: fakePrayerRepository())`).
Only tests that check the real bundled data, or read files, are native-only (`@TestOn('vm')`
or `skip: kIsWeb`).

Flutter UI convention: use `flutter_hooks` for screen and component lifecycle/local state. Prefer
`HookWidget` for hook-driven widgets, and `HookConsumerWidget` when Riverpod is introduced. Keep
domain models and repositories independent of Flutter hooks.

---

## Commit style

- Commit your changes when you finish a task, after verifying them.
- Use conventional commits: `feat:`, `fix:`, `chore:`, `docs:`.
- Keep commit messages in English even though content is in Malagasy.
- Scope commits narrowly — one category or one concern per commit.

---

## Agent skills

### Issue tracker

Issues live in GitHub Issues for `darijavan/vavaka`, managed with the `gh` CLI. Use them for the tickets, specs and triage the engineering skills create; the Notion task board (above) stays authoritative for project phases and tasks. See `docs/agents/issue-tracker.md`.

### Triage labels

The five default triage labels: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` and `docs/adr/` at the repo root. See `docs/agents/domain.md`.
