# Developer tools (not part of the addon)

Nothing in this folder ships to players: `tools/release.sh` packs only the files the game loads.

## Screenshots for the README and CurseForge page

Same method as LeanPad: a developer-only addon records where the frame is on screen and takes the screenshot,
then a script crops it, so only the Quest Triage panel (or the map with its tooltip, or Settings) is kept and chat
and other players' names stay out.

1. `QuestTriageShots/` is junctioned into `_forever_\Interface\AddOns\QuestTriageShots`. Enable **Quest Triage Shots**
   in the AddOns list at the character screen.
2. Set up each moment in game, then type its command (table below).
3. `/reload` so WoW saves the records, then run `sh tools/screenshots.sh` from the repo root. It crops each shot into
   `docs/images/<name>.png`. The first run builds a small ImageMagick Docker image (`Dockerfile.shots`); later runs
   take seconds.
4. Check each image before using it.

| Set up in game | Then type |
| --- | --- |
| Stand inside a quest area: "Do … here" with the objective checklist | `/qtshots quest-area` |
| World map open, mouse over the pin so its tooltip shows | `/qtshots pin-tooltip` |
| An "Equip …" step on the Next card | `/qtshots gear` |
| Esc > Options > AddOns > Quest Triage | `/qtshots settings` |
| Power Leveling on, panel expanded with **+** so the route timeline shows under the Next card | `/qtshots route` |

A shot keeps one window plus the tooltip over it: Settings, else the world map, else the panel. Retaking a name
replaces its old record.

## Refresh the party gallery

Use a solo character out of combat on the current build. Expand the tracker with **+**. Capture only the addon, at native resolution, leaving the **Party preview** label visible. Keep chat, player names and other trackers out of frame.

| File in `docs/images/` | In-game view | Bounds |
| --- | --- | --- |
| `party-duo.png` | `/questtriage party demo 2 13` | Party section through **Exit demo** |
| `party-trio.png` | `/questtriage party demo 3 2` | Tracker title through **Exit demo** |
| `party-five.png` | `/questtriage party demo 5 5` | Party section through **Exit demo** |
| `solo-tracker.png` | `/questtriage party stop` | Whole tracker |

The trio and five-player previews can use objectives from your quest log. Check the names, counts and meeting point against the README captions after each capture.

### Render the cover

Open [readme-cover.html](readme-cover.html) in Chrome on Windows. The page uses the logo and the trio screenshot directly. Capture the 1200 × 544 viewport at 100% zoom and device scale 1 as `docs/images/cover.png`. The illustration uses a fixed seed. No remote fonts or external images are needed.

### Render the mode artwork

Open [gallery.html](gallery.html) in the same browser. Append the fragment below to show one mode at a time. Capture the viewport at the listed size with device scale 1.

| Fragment | Viewport | Destination |
| --- | --- | --- |
| `#duo` | 1000 × 356 | `docs/images/duo-play.png` |
| `#solo` | 1000 × 550 | `docs/images/solo-play.png` |

Keep the embedded screenshots and their captions in sync with the [gallery](../docs/gallery.md).

## Releases

`release.sh` builds `QuestTriage-v<version>.zip` (the `.toc`, the Lua files it lists, the icon and the license) and
uploads it to GitHub Releases and CurseForge for WoW: Forever. A new stable version heading in `CHANGELOG.md`
triggers automatic publication on main. For a beta, add a dated section such as `## [1.0.0-beta.1] - 2026-12-13`
and preview the ZIP and notes with `DRY_RUN=1 bash tools/release.sh 1.0.0-beta.1`. Publish by pushing the matching
version tag after tests pass. See the [release steps](../CURSEFORGE.md#4-automatic-uploads).

## Power Leveling quest catalog

`RouteCatalog.lua` is generated, don't edit it by hand. Extract the QuestieDB Forever 1.1.3 addon somewhere, then
run `node tools/build-route-catalog.cjs <path to that folder>`; it rewrites `RouteCatalog.lua` in the repo root. The script refuses any other QuestieDB
version: review the schema and the provenance notes in `Libs/LICENSES.md` and `docs/power-leveling.md` before changing it.

## CurseForge description

The CurseForge description is made from `README.md`: after changing the README, run
`sh tools/curseforge-description.sh --update` to refresh `CURSEFORGE-DESCRIPTION.md` (the Test workflow fails if you forget).
