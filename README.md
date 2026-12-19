# Flare & Frost (working title)

A two-hero co-op puzzle platformer for iPhone and iPad. Flare (fire) and Frost (ice) must both reach
their doors. Play solo by swapping heroes, or online with a friend or a random partner (Game Center).

- `app/` — native Swift app (SwiftUI menus, SpriteKit gameplay), generated with XcodeGen on CI.
- `app/FlareFrost/Resources/Levels/` — level JSON (format: the designer's LEVEL-FORMAT.md).
- `tools/make-levels.mjs` / `tools/validate-levels.mjs` — level source and checks.
- `handoff/` — the designer's package (local only, not in git).

Builds: `.github/workflows/ios-ci.yml` (tests + screenshots of every screen) and
`.github/workflows/testflight.yml` (signed build to TestFlight).
