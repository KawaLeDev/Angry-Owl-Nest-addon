# Working rules for Angry Owl Nest (in-game addon)

- **Save every change**: after any code or doc change, run `luacheck . && lua5.1 tests/run.lua && lua5.1 tests/ui.lua`
  (all green), then commit and push to `origin main` (public repo KawaLeDev/Angry-Owl-Nest-addon).
- **Public repo**: never commit secrets, tokens, personal data or anything about the private Discord bot beyond
  the export contract (`contracts/`).
- **Releases**: bump `## Version` in the .toc, then a tag `vX.Y.Z` (or `vX.Y.Z-beta1`) publishes to CurseForge
  (project 1864877) through `.github/workflows/release.yml`. Publishing is public: only on Kawa's go.
  Versioning (Kawa 2026-12-12): each CurseForge release bumps the minor version, tag `v0.10.0`, `v0.11.0`...
  (stable files; no more -betaN). Right after a release, set the .toc to the next one (0.10.0 released -> 0.11.0),
  so dev builds (0.11.0-devN) sort after the release and before the next one. Rewrite CHANGELOG.md before each release.
- **Dev builds**: NONE unless Kawa asks (Kawa 2026-12-16: Kawa only tests in game, from CurseForge releases;
  save tokens). Pushes to main only run the tests; the `dev` pre-release is made only by hand (Actions > ci >
  Run workflow) when Kawa asks. Don't install builds on Kawa's PC unless asked.
- Blizzard addon policy: free, readable code, no in-game donation requests or ads, no protected actions,
  nothing sent to chat without a click.
- New features go in a module (`AngryOwlNest/Modules/`) with its page (`AngryOwlNest/UI/Pages/`); data shared
  between clients goes through `Net/Replica.lua` with a strict schema; follow the compatibility rules
  (docs/ARCHITECTURE.md §13) and add an export section when the bot may need the data.
- WoW Forever runs the modern (Midnight) client, Interface 16001: combat data is secret; verify Forever facts.
- The owner (Kawa) is not a developer: user-facing docs (README, docs/*.md for players) step-by-step and short.
- Members do (almost) nothing: no manual entries, no "sync" button; the addon reads what the game shows and
  shares it silently. Only officers configure things (docs/DECISIONS.md D29).
- Art direction: docs/UI.md (black glass, gold highlights, game icons next to their words, small gold cards).
  Decide the look there once; redraws only apply it, and only on screens Kawa asks for.
- Always write "addon" in one word, never with a hyphen: texts, docs, pictures (Kawa 2026-12-29).
- Everything is English only (Kawa, 2026-12-10): addon UI, data texts, docs, file names, descriptions and
  metadata. No translations, no locale switch. Docs name buttons and pages exactly as the game shows them.
- The Windows app is in `companion/` (Go): after a change there, `cd companion && go vet . && go test .`; CI runs it on Windows.
  Its releases are tags `app-vX.Y.Z` (= companion/VERSION), only on Kawa's go, and never marked "latest".
