# Publishing Quest Triage on CurseForge

[Project listing](https://www.curseforge.com/wow/addons/quest-triage-leveling-guide-quest-helper) · [Description](CURSEFORGE-DESCRIPTION.md) · [Gallery](docs/gallery.md)

## 1. Project fields

| Field | Value |
| --- | --- |
| Name | Quest Triage - Leveling Guide & Quest Helper |
| Project slug | `quest-triage-leveling-guide-quest-helper` |
| Project summary | WoW Forever leveling guide for Solo Play and Duo Play. Follow a live compass, compare quest progress and level with up to four friends. |
| Main category | Quests & Leveling |
| Other relevant categories | Map & Minimap · Bags & Inventory |
| Game | WoW: Forever |
| License | GPL-3.0 |
| Logo | [400 × 400 logo](media/logo-400.png) |
| Source | [GitHub](https://github.com/tamuir/QuestTriage) |
| Issues | [GitHub Issues](https://github.com/tamuir/QuestTriage/issues) |
| Optional integration | [Questie](https://www.curseforge.com/wow/addons/questie) |

## 2. Description

The [README](README.md) supplies the description. Run `sh tools/curseforge-description.sh --update` after changing it. The generator keeps the cover and feature panels, links the guides on GitHub and removes the duplicate project heading and development notes.

Use [CURSEFORGE-DESCRIPTION.md](CURSEFORGE-DESCRIPTION.md) in the site's Markdown editor. The images and guides need to be on GitHub's main branch for the links to work publicly. Check that the availability note matches the build players can download before publishing the description.

## 3. Gallery order and captions

Use the [cover](docs/images/cover.png) as the featured image. The two mode panels combine in-game captures with text. The remaining four images show the tracker directly. All party captures use simulated teammates.

| Image | Gallery title | Caption |
| --- | --- | --- |
| [Cover](docs/images/cover.png) | Quest Triage · Solo Play & Duo Play | Follow the gold route and check the teal party bars. This three-player preview shows who still needs Webwood Venom. |
| [Duo Play](docs/images/duo-play.png) | Duo Play · One more hunt? | You're ready for the boat. Your partner needs two more wolf pelts. See the choice in the two-player preview. |
| [Solo Play](docs/images/solo-play.png) | Solo Play · Your next stop | Follow the compass to a hand-in, check the next pickup and see your XP forecast. |
| [Duo tracker](docs/images/party-duo.png) | Two players · Before you leave | The duo preview keeps the next travel step visible while you help a partner finish. |
| [Trio tracker](docs/images/party-trio.png) | Three players · Who needs help? | In this preview, two players are ready and Thoran needs four more drops. |
| [Five-player tracker](docs/images/party-five.png) | Five players · Meet up again | Vela is out of range in this preview. The tracker suggests a shared objective as a meeting point. |
| [Solo tracker](docs/images/solo-tracker.png) | Solo tracker · From hand-in to level-up | See your travel time, numbered route, XP forecast and available quests in one panel. |

See the [capture instructions](tools/README.md#refresh-the-party-gallery) to refresh the images.

## 4. Automatic uploads

The project ID is in `QuestTriage.toc` under `X-Curse-Project-ID`. The release workflow reads the CurseForge API token from the GitHub Actions secret `CF_API_KEY`.

**Beta builds** need a version heading such as `## [1.0.0-beta.1] - 2026-12-13` in `CHANGELOG.md`. Push the commit to main, wait for Test to pass, then push the matching `v1.0.0-beta.1` tag. The workflow publishes a GitHub prerelease and a CurseForge Beta. Avoid running the workflow manually on main for a beta. That option republishes the newest stable version.

**Stable builds** use a plain three-part version heading. Pushing a new untagged stable version to main starts testing, tagging and publication automatically.

Both paths stamp the version in the packaged manifest and upload the matching changelog section. Update the project description, summary and gallery separately.

## 5. Release checklist

- [ ] Check the tracker, map pin, compact view and party preview in WoW. Run `/qt debug` if something looks wrong.
- [ ] Run `sh run-tests.sh` and `lua5.1 tests/party.lua --stress`.
- [ ] Confirm the description matches the README and all public image links load.
- [ ] Update the description, gallery, featured image and summary for the released build.
- [ ] Reply to the comments addressed by the release.
