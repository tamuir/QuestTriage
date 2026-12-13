![Quest Triage for WoW Forever. Solo Play and Duo Play with a three-player tracker preview.](https://raw.githubusercontent.com/tamuir/QuestTriage/main/docs/images/cover.png)

**A leveling guide and quest helper for WoW: Forever.** Quest Triage reads your quest log and points a live compass toward your next stop. Follow your own route in **Solo Play** or compare progress with friends in **Duo Play**.

**[Download 1.0.0-beta.1](https://github.com/tamuir/QuestTriage/releases/download/v1.0.0-beta.1/QuestTriage-v1.0.0-beta.1.zip)** · [CurseForge files](https://www.curseforge.com/wow/addons/quest-triage-leveling-guide-quest-helper/files/all) · [Stable release](https://github.com/tamuir/QuestTriage/releases/latest) · [Screenshot gallery](https://github.com/tamuir/QuestTriage/blob/main/docs/gallery.md) · [Player guide](https://github.com/tamuir/QuestTriage/blob/main/docs/guide.md)

> **Level together in the 1.0 beta.** On CurseForge, choose the **Beta** file for the new tracker and Duo Play. Everyone in your party should install the same beta and enable **Plan with your party**. [What's new](https://github.com/tamuir/QuestTriage/releases/tag/v1.0.0-beta.1)

# Play with your partner. Bring your friends.

![Duo Play for 2–5 players. The WoW preview shows Arwyn at four of six wolf pelts. Help a teammate or continue to the boat.](https://raw.githubusercontent.com/tamuir/QuestTriage/main/docs/images/duo-play.png)

**Duo Play** starts with two people and scales to five. See what your partner still needs before you leave a quest area. Each player keeps their own XP forecast, even when you're different levels.

| Party size | What you can do together |
| --- | --- |
| [**2 · You and your partner**](https://raw.githubusercontent.com/tamuir/QuestTriage/main/docs/images/party-duo.png) | Compare objective counts, spot a missed pickup and help each other finish before leaving. |
| [**3 · A trio of friends**](https://raw.githubusercontent.com/tamuir/QuestTriage/main/docs/images/party-trio.png) | Open **Still working** to see who needs what. Pick a shared quest or catch up on an earlier step in the chain. |
| [**4–5 · A party of friends**](https://raw.githubusercontent.com/tamuir/QuestTriage/main/docs/images/party-five.png) | Find the player out of range, choose a meeting point and check which flights the group can afford. |

## Three ways to play together

- **Level together** gives nearby shared quests more weight and accounts for what each player still needs.
- **Follow leader** favors the leader's current quest when your character can do it.
- **Independent** keeps your own route while you compare progress.

**Missed a pickup?** See which quests a nearby giver offers that your friends already have. Offer a shareable quest with one click. WoW checks who can accept it.

**Need a vendor stop?** Choose **Go solo · 5 min**. Your friends can keep moving. Rejoin early or let sharing resume automatically.

[Set up your party](https://github.com/tamuir/QuestTriage/blob/main/docs/party.md#set-up-your-party) · [See all party features](https://github.com/tamuir/QuestTriage/blob/main/docs/party.md) · [What gets shared](https://github.com/tamuir/QuestTriage/blob/main/docs/party.md#what-the-party-can-see)

# Find your next quest at a glance

![Solo Play. Follow the compass 308 yards to hand in Iverron's Antidote for 360 XP, check the next pickup and see XP left to level.](https://raw.githubusercontent.com/tamuir/QuestTriage/main/docs/images/solo-play.png)

**Solo Play** starts with the quests you already have. The gold marker shows your current stop. The blue bar shows how much XP you'll still need after the hand-in. Change zones or pick up a quest and the route adapts.

## Solo features

| Feature | How it helps |
| --- | --- |
| **Power Leveling** | Compares XP and travel time for whole trips. Near a level-up, it looks for the quickest way to close the gap. |
| **Batch** | Groups nearby objectives, pickups and hand-ins so you can clear a hub before moving on. |
| **One at a time** | Keeps you on one quest through the hand-in, then picks the next. |
| **Travel and map pins** | Follows known flights, boats and other travel options. Flags flight paths worth learning along the way. |
| **Gear and supplies** | Compares rewards and bag upgrades, flags repairs and can sell grey items at a vendor. |

**In a busy quest hub?** Longer route searches run in short bursts. Switching targets updates the fight warning without recalculating your route.

**Prefer a smaller tracker?** Use **−** for the next step and your chosen leveling stat. Use **+** to bring back the timeline and quest lists.

[Full-size solo tracker](https://raw.githubusercontent.com/tamuir/QuestTriage/main/docs/images/solo-tracker.png) · [Explore the controls](https://github.com/tamuir/QuestTriage/blob/main/docs/guide.md#controls) · [Customize your panel](https://github.com/tamuir/QuestTriage/blob/main/docs/guide.md#settings) · [All commands](https://github.com/tamuir/QuestTriage/blob/main/docs/guide.md#commands)

# Get started

1. **Install Quest Triage** for WoW: Forever. The bundled catalog covers 970 quests from levels 1–60. [Questie](https://www.curseforge.com/wow/addons/questie) is optional and adds more quests, item sources and spawn locations.
2. **For Solo Play**, log in and follow the Next card. Type `/qt` to show or hide the tracker and `/qt options` to customize it.
3. **For Duo Play**, each player installs the addon and enables **Options → AddOns → Quest Triage → Party → Plan with your party**. Invite your partner or up to four friends.

## Try a party while you're solo

The party screenshots show the built-in preview with simulated teammates in WoW. Run one of these commands out of combat. Practice leaves your real route, quest log and sharing preferences alone.

| Preview | Command |
| --- | --- |
| **2 players** · Help Arwyn before the boat leaves | `/questtriage party demo 2 13` |
| **3 players** · Find out who still needs venom | `/questtriage party demo 3 2` |
| **5 players** · Regroup with a friend who's far away | `/questtriage party demo 5 5` |

Choose **Exit demo** or type `/questtriage party stop`. [Explore all 15 scenarios](https://github.com/tamuir/QuestTriage/blob/main/docs/party.md#practice-while-solo).

## Help and credits

Available in **English and German**. If another addon uses `/qt`, use `/questtriage`. For a bug report, run `/qt debug`, review the text and include it in a [GitHub issue](https://github.com/tamuir/QuestTriage/issues).

The planner uses Forever quest facts from QuestieDB, travel facts from Polestar and its upstream contributors, and native game observations. Map pins and coordinate conversion use HereBeDragons by Nevcairiel with LibStub and CallbackHandler from Ace3. [Resource review](https://github.com/tamuir/QuestTriage/blob/main/docs/power-leveling.md) · [Bundled credits](https://github.com/tamuir/QuestTriage/blob/main/Libs/LICENSES.md) · [GPL-3.0](https://github.com/tamuir/QuestTriage/blob/main/LICENSE.md)
