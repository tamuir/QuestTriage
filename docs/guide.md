[Quest Triage](../README.md) / [Party guide](party.md)

# Player guide

Quest Triage opens when you log in. Read the **Next** card for your current task and follow the compass. Click the card to pin a destination. Hover over any quest for its objectives, the reason for the recommendation and the location.

[Route styles](#choose-a-route-style) · [Quest lists](#read-your-quest-log) · [Controls](#controls) · [Settings](#settings) · [Commands](#commands) · [FAQ](#faq)

## Choose a route style

| Style | How it plans |
| --- | --- |
| **Power Leveling** | The default compares complete trips by XP per minute, including travel, pickups, objectives and hand-ins. Near a level-up, it checks which trip can get you there soonest. |
| **Batch** | Finish nearby objectives together and clear the hand-ins and pickups in a hub before moving on. |
| **One at a time** | Finish and hand in the current quest before starting another. |

![Solo tracker showing Iverron's Antidote, a 308-yard compass reading and the next three stops](images/solo-tracker.png)

The gold marker shows your current stop. A check appears once the game confirms completion. The footer opens up to ten stops at a time. Hover over a stop for NPC names, coordinates and individual steps.

Power Leveling plans trips from your position, quest progress and available travel. It checks the next objective and hand-in as well as the pickup. When two independent local quests share a hand-in, the planner can suggest picking up one or both before leaving the giver. It checks available quest log slots, keeps each quest’s objectives in order and compares the time for a shared return with separate trips. This works with catalog quests and live Questie offers when the locations and rewards are known. The pickup list keeps quests on your current continent when map data is available. The planner still considers travel between continents.

The planner considers boats, zeppelins, the tram, portals, known flights, hearthstones and class teleports. It measures flight times as you fly. Learn a suggested flight path by speaking to the flight master. The planner can use that flight once the game confirms the connection and fare.

**Timed quests first** can prioritize a quest such as *Need for a Cure* immediately, only near the deadline or never.

## Read your quest log

| Section | What to do |
| --- | --- |
| **Turn in** | Collect your rewards. |
| **Do now** | Check the recommended objectives and travel time. |
| **Pick up** | Visit a nearby giver or open a quest-starting item in your bags. |
| **Needs a group** | Consider bringing help. |
| **Save for later** | Check the suggested level to return. Two deaths on a quest can also move it here. |
| **Drop** | Review grey or failed quests. You decide what to abandon. |

Talk to a quest giver to check which follow-ups are available. Right-click a pickup to skip it. Event quests show the event name and stay out of the automatic route.

Questie can add nearby spawn locations and item sources. When you need an item before you can finish a quest, check the pin for the prerequisite and the next destination. If kills are slow, look for a denser hunting spot.

Hold **Alt** to see and click through Quest Triage's world map marker.

## Gear and travel tips

- **Gear** compares class-appropriate quest rewards and bag items. A two-hander has to beat both equipped items together. Click **Equip** to use an upgrade, or right-click to dismiss it. You choose quest rewards yourself.
- **Training** checks your spellbook for newly unlocked spells.
- **Repairs** points you to a nearby vendor below 25% durability. Automatic grey item sales are optional.
- **Hearthstone** suggests inns near your current quests when your bind is far away. You can skip an inn or turn off suggestions.
- **Combat** flags risky targets by level and status. If you die, follow the arrow back to your body.

## Controls

| Action | Result |
| --- | --- |
| Click a destination | Pin it and optionally open the map. |
| Shift-click a quest | Link it in chat. |
| Right-click a quest | Open its menu to find it on the map, open the log, share, defer, hide, skip or review abandonment where available. |
| **+** or **−** | Expand the route and lists or switch to compact mode. |
| Click the route footer | Switch between the short timeline and the longer route. Scroll with the mouse wheel. |
| Use the minimap addon menu | Click to reopen the panel, or right-click for settings. |

Set shortcuts for showing the tracker and going to the next step under **Options → Keybindings → AddOns**.

## Settings

Click the gear on the tracker or type `/qt options` to open **Options → AddOns → Quest Triage**.

- **Quest Triage** lets you choose how to plan your route, prioritize timed quests, open the map, show tips and sell gray items.
- **Panel** controls compact mode, the leveling stat, position lock, combat fade, size and opacity.
- **Party** lets you choose how to level together, manage sharing for this character and preview a group while solo.

In compact mode, a slim bar tracks progress on your current quest. Inside the quest area the card shows how many objectives remain. When only one is left, it shows that objective. A short gold highlight under the header marks progress or a confirmed hand-in. Teal marks the moment the whole party is ready.

Choose time to level, XP per hour or quests to level as the compact stat. Lowering the background opacity adds a dark text outline. Combat fade keeps the tracker out of the way.

## Commands

Use `/questtriage` instead of `/qt` if another addon has claimed the shorter command.

| Command | What it does |
| --- | --- |
| `/qt` | Show or hide the panel |
| `/qt options` | Open the settings |
| `/qt power` | Enable Power Leveling |
| `/qt route` | Show each stop, its quest rewards and the XP left to level |
| `/qt route bands` | Browse catalog zones for your race and faction by level band |
| `/qt route 21` | Preview up to three trips for that level from your current position |
| `/questtriage party on` or `/questtriage party off` | Enable or stop sharing for this character |
| `/questtriage party demo 3` | Preview a group of 2–5 while solo and out of combat. Omit the number for two players. |
| `/questtriage party demo 3 5` | Start a three-player preview directly at scenario 5 (regrouping). Choose a scenario from 1–15. |
| `/questtriage party live 3` | Practice with simulated teammates while you quest solo. Choose 2–5 players. |
| `/questtriage party quests` | Browse the consenting group's quest logs, four quests at a time |
| `/questtriage party next` or `/questtriage party stop` | Advance or exit the preview. You can also click the panel. |
| `/questtriage party pause` or `/questtriage party resume` | Pause sharing for five minutes or rejoin early |
| `/questtriage party status` or `/questtriage party resync` | Check member status or request fresh progress |
| `/qt stats` | Check session and recent XP per hour, time to level and objective pace |
| `/qt unhide` | Bring back hidden and skipped quests and items |
| `/qt reset` | Move the panel back to its starting spot |
| `/qt debug` | Details for a bug report, ready to copy |

## FAQ

**Can I level without Questie?**

Yes. The bundled catalog covers 970 quests from levels 1–60. The game supplies your log and map markers. [Questie](https://www.curseforge.com/wow/addons/questie) adds offer checks, more quests, item sources and spawn areas.

**Which game and languages are supported?**

WoW: Forever, in English and German. Untranslated text falls back to English.

**What data does it share?**

Leveling history and flight measurements stay on your computer. Quest Triage uses short discovery messages in parties until you decline. Enabling party planning allows the addon to send active quest IDs, objective counts and affordable connections from a nearby flight master through WoW's party addon channel. Other addons in the party can receive that channel. Hidden quests are excluded. Peer progress stays in memory. Each character saves a counter so teammates can recognize delayed updates after a UI reload. Turning sharing off clears local peer data and sends a stop signal when messaging is available. See [party privacy and travel sharing](party.md#what-the-party-can-see).

**How do I report a bug?**

Run `/qt debug`, press **Ctrl+C** and review the text before pasting it into a [GitHub issue](https://github.com/tamuir/QuestTriage/issues). Include what you expected to happen.
