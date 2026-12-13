<p align="center"><img src="media/logo-512.png" alt="Quest Triage logo: a glowing quest mark under a glass dome, set in brass gears with a compass" width="160"></p>

# Quest Triage

**Quest Triage is a leveling guide and quest helper for WoW: Forever that tells you the single best thing to do next.** It reads your quest log, bags, gear and position, then points a live arrow at your next quest, hand-in or pick-up. No route to memorize and no guide to read: one card says what to do now.

Works **with or without Questie**: a bundled catalog of 970 quests (levels 1–60) plans power-leveling routes on its own, and Questie adds more quests to pick up, turn-in NPC names, missing items and monster spawn areas. In English and German.

![Quest Triage in the Barrens: the Next card says Hand in Enraged Thunder Lizards, +1,700 XP, about a minute south-west, with the route timeline under it (one stop done, the current hand-in, Hand in Lakota'mani next, 31 more stops, about 95 minutes), then the quest lists: Turn in, Do now, Needs a group, Save for later and Drop](docs/images/next-step.jpg)

## Leveling guide that adapts to you

**Power Leveling** starts automatically and compares trips from your current position: pick up, objectives, travel and hand-in, scored by XP per minute. It includes 970 quests from levels 1–60 and can start with an empty log. Near the next level it compares ready hand-ins with nearby work that covers the XP gap, and picks the trip that levels you soonest. The compact panel shows your next action, the XP left after the current hand-in and one leveling stat you choose: time to level, XP per hour or quests to level. Expand it with **+** and the route hangs off the Next card as a numbered timeline: the stop you just finished (checked once the game confirms it), the one you're on and the next, with the XP each hand-in pays and the time to level. Click the footer for ten stops at a time and scroll with the mouse wheel; hover a stop for its NPC, coordinates and every step. It updates as you move, earn XP and finish quests.

![The Quest Triage route timeline: the Next card says Hand in Enraged Thunder Lizards, +1,700 XP, about a minute south-west; under it a gold line runs from a checked stop through stop 2, the current hand-in, to stop 3, Hand in Lakota'mani for +1,300 XP, then 31 more stops, about 92 minutes and 23,000 quest XP](docs/images/route.png)

*The route at a glance: done, now and next, numbered, with the XP each stop pays.*

- **One clear next step.** Hand in, pick up, go do, or fix something first, chosen for where you're standing right now.
- **Live waypoint arrow and travel time** ("~2 min NW"), plus a map pin with a full tooltip.
- **Objective checklist** on the card: see what's done and what's left at a glance.
- **Three leveling styles.** Power Leveling (default) plans whole trips; Batch clears every quest in a hub before you leave and does nearby objectives in one trip; One at a time finishes, hands in, then picks up the next.
- **Stays on track.** It sticks with the quest you're doing and finishes what you started instead of jumping around.
- **Timed quests first.** Need for a Cure and other quests with a timer jump to the top, with the minutes left. Prefer them only near the end, or never? It's a setting.
- **Plans your travel.** Boats, zeppelins, the tram, portals, flight paths you know (and ones worth learning on the way), your hearthstone and class teleports, all in one route. Flight times are measured from your own flights.
- **Level with friends.** Opt in when another Quest Triage player joins. Compare progress, offer a missing quest and see who still needs help. Preview the party panel solo with `/questtriage party demo 3`.

![The Next card in a quest hub: Hand in Raptor Thieves to Gazrog, 2 more to do here](docs/images/batch-hub.jpg)

*Clear a hub before you leave: Batch mode walks you through every hand-in and pick-up nearby first.*

## Quest helper: your quest log, sorted

**Turn in · Do now · Pick up · Needs a group · Save for later · Drop**, each with a one-line reason. Hover any line for the objectives, the reason and the exact location; click to pin it on your map.

- **Quest items in your bags**: an item that starts a quest you don't have yet becomes the next step, "Open" it.
- **Nearby quests you haven't picked up yet**, worth doing at your level, nearest first, from givers within a few minutes' walk. Don't want one, or your friends already did it? Right-click and skip it. Event quests (Darkmoon Faire and holidays) are listed with the event's name but never pull you off your route. Talk to a quest giver and it checks what they really offer you: a follow-up you can't take yet drops off the list until you can.
- **Save for later** shows the level to come back at; **Drop** flags grey and failed quests.
- **Inside a quest area**, Power Leveling uses the nearest objective location from Questie when available. The Next card shows the target and distance, plus the count for a single objective.
- **Catches blocked quests**: needs an item first? It says where and how to get it, with two map markers.
- **Real hunting grounds**, not a lone spawn at the edge of the map; if kills are slow, it suggests a denser spot.

![The Next card: Pick up Apothecary Zamah from Apothecary Helbrim, under a minute north-west, with nearby quests to pick up listed below](docs/images/pick-up.png)

*Never miss a quest: nearby quest givers worth your time, nearest first.*

![The world map with the Quest Triage pin's tooltip: The Demon Seed needs an item, first pick up a Flawed Power Stone at The Barrens 62.3, 20.0, about 3 minutes north-east, then complete The Demon Seed](docs/images/pin-tooltip.jpg)

*Map pins that explain themselves: the step, what you need first and how to get it, exact coordinates and distance, and where to go after.*

## Level faster and get stronger

- **Gear upgrades** from quest rewards and your bags, judged on real stats for your class (never cloth for a Warrior). One click to equip. A two-hander has to beat your weapon and shield together, right-click stops an item you don't want, and a setting turns off equip suggestions from your bags.
- **Trainer spells** read from your spellbook: it tells you when new spells unlock, so no wasted trips.
- **Learns from your deaths**: die twice on the same quest and it moves to Save for later.
- **Death handling**: release, run back with the arrow, resurrect, carry on.
- **Nearest repair vendor** when your gear drops below 25%: click to pin it.
- **Hearthstone tip**: in a town far from where your hearthstone is set, it suggests making that inn your home, so your hearthstone brings you back to where you're questing (not in a city your mage can teleport to). Right-click to skip an inn, or turn it off in settings.
- **Fight check**: target a monster and see if it's risky (level, elite, rare).
- **Auto-sell grey items** at any vendor.

![The Next card: Equip Charger's Armor of Strength, +2 Strength and -8 Armor, already in your bags](docs/images/gear.png)

*Upgrades judged on real stats for your class, with the exact trade shown.*

## Easy to read

Readable colors (7:1 contrast), every line one row, details on hover, adjustable size and background opacity (see-through text gets a dark outline, so it stays readable over anything), and it fades in combat so it never blocks the fight.

In compact mode, a slim bar tracks progress on your current quest. Inside the quest area the card shows how many objectives remain. When only one is left, it shows that objective. A short gold highlight under the header marks progress or a confirmed hand-in. Teal marks the moment the whole party is ready.

Click the gear on the tracker or type `/qt options` to open **Options → AddOns → Quest Triage**.

- **Quest Triage** lets you choose how to plan your route, prioritize timed quests, open the map, show tips and sell gray items.
- **Panel** controls compact mode, the leveling stat, position lock, combat fade, size and opacity.
- **Party** lets you choose how to level together, manage sharing for this character and preview a group while solo.

## How to use

The panel opens on login. Everything is in the Next card and the lists; hover any line for details.

- **Click a line:** map pin there, and the map opens.
- **Shift-click a quest:** link it in chat.
- **Right-click a line:** show on map, open in quest log, share with party, save for later (until a level you pick, or until you bring it back), hide, skip a quest to pick up, abandon (Drop list), try again.
- **Click an Equip step:** puts the item on.
- **+** shows the route and quest lists. **−** folds the panel to the Next card.
- **Route footer:** click for ten stops at a time (mouse wheel scrolls them), click again for done, now and next.
- **Closed it?** Bring it back from the minimap's addon menu (right-click there for the settings), with `/qt`, or with a key.
- **Keys** (Options > Keybindings > AddOns): show or hide the panel, and go to the next step (same as clicking the card).
- **At the reward window** it names the choice that's a clear upgrade for you, in chat. The pick stays yours.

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
| `/qt stats` | Your leveling stats: XP per hour (session and recent), time to level, how fast objective credits come in |
| `/qt unhide` | Bring back hidden and skipped quests and items |
| `/qt reset` | Move the panel back to its starting spot |
| `/qt debug` | Details for a bug report, ready to copy |

## FAQ

**Does it work without Questie?**
Yes. The bundled catalog supplies pickups, objectives and hand-ins. The game supplies your quest log and its map markers. Questie adds offer checks, more quests, item sources and spawn areas. [Questie on CurseForge](https://www.curseforge.com/wow/addons/questie)

**Which languages?**
English and German. Anything not translated yet shows in English.

**Which game versions are supported?**
WoW: Forever. Other versions aren't tested yet.

**Is it a step-by-step leveling route?**
Power Leveling plans trips from your position, quest progress and available travel. It checks the next objective and hand-in as well as the pickup. When two independent local quests share a hand-in, the planner can suggest picking up one or both before leaving the giver. It checks available quest log slots, keeps each quest’s objectives in order and compares the time for a shared return with separate trips. This works with catalog quests and live Questie offers when the locations and rewards are known. The pickup list keeps quests on your current continent when map data is available. The planner still considers travel between continents.

Learn a suggested flight path by speaking to the flight master. The planner can use that flight once the game confirms the connection and fare.

**Does it collect any data?**
Leveling history and flight measurements stay on your computer. Quest Triage uses short discovery messages in parties until you decline. Enabling party planning allows the addon to send active quest IDs, objective counts and affordable connections from a nearby flight master through WoW's party addon channel. Other addons in the party can receive that channel. Hidden quests are excluded. Peer progress stays in memory. Each character saves a counter so teammates can recognize delayed updates after a UI reload. Turning sharing off clears local peer data and sends a stop signal when messaging is available.

## Leveling together

Open **Options → AddOns → Quest Triage → Party** and enable **Plan with your party**. To try it first, click **Start preview** while solo and out of combat, then close Options. The preview simulates two teammates and leaves your sharing preference unchanged. Characters that enabled the previous, narrower sharing option need to opt in again. Use the full command `/questtriage` if another addon uses `/qt`.

- **Level together** ranks Power Leveling trips using nearby participants' shared quests and remaining work. For each matching objective, the planner uses the highest count still needed by any nearby participant, including you. If you need five wolves and a teammate needs three, the estimate allows for five. If they need three boars instead, it allows for both targets. When objectives differ between logs, the planner falls back to overall progress. Your XP and level forecast stay personal. The separate near-level search still targets your own level. Players can see different recommendations.
- **Follow leader** prioritizes the leader's current quest when your planner can do it. The leader needs Power Leveling visible to send a current route.
- **Independent** shows progress while keeping your own route and travel options.

**Heading to a vendor or trainer?** Expand the party section and click **Go solo · 5 min**. You stay in the group. Once teammates receive the pause, Quest Triage stops asking them to wait for you or follow your route. Your tracker switches to solo planning and clears temporary party priorities, catch-up and meeting pins.

Click **Rejoin party planning** to return early. Otherwise sharing resumes after five minutes, even with the panel closed, once combat and chat restrictions clear. Your saved party mode stays the same. Leaving the group, joining a raid or reloading ends the pause. Turning sharing off cancels automatic return.

When someone pauses or turns sharing off, the other players see **Not sharing** in the expanded roster if at least two players are still synced. The tracker leaves that person out of ready counts and update requests. In a duo, the party section disappears for the remaining player. A missing or expired report still prevents the tracker from declaring everyone ready.

Try `/questtriage party demo 3 15` while solo. Watch **Arwyn's view** change from 2/3 ready to 2/2 when you take a break. Rejoin to see your progress return. Try `/questtriage party demo 2 15` for the duo version.

**Mixed levels and quest chains.** In Level together, a shared quest can earn up to 75% more weight in the trip ranking before travel and extra work are taken into account. The bonus scales with the share of nearby teammates who have the quest and can work on it. If only one of two nearby teammates has it, the bonus is 37.5%. A teammate more than two levels below the quest still contributes to the time estimate, but only counts toward the bonus once ready to hand in or within two levels. The planner uses levels visible in your client. An unknown level leaves the usual shared quest preference in place. A current route alone can confirm a match, but only a current quest log counts as evidence of a missing quest.

Hover the Next card for the group time estimate. For mixed levels, it shows your own XP because rewards can differ. Otherwise it estimates group XP using your reward for each player reporting the quest. Hover a teammate or an entry in **Party quests** to see level warnings and known prerequisites still in progress. An amber level warning is a difficulty estimate. You can still prioritize that quest manually.

Try `/questtriage party demo 3 12` while solo. Click **Practice level-up** to move a simulated teammate from level 14 to 15 on a level 17 quest. Watch the ranking bonus change, then choose **Reset preview** to repeat. This leaves your real quest log and route untouched.

While you work, Power Leveling highlights an objective you and nearby teammates still need. It favors the one shared by the most nearby players. This hint leaves the route and map pin alone. Try it solo on an unfinished quest with `/questtriage party live 3`.

**Before leaving.** The Next card checks consecutive hand-ins at the same stop. If one nearby teammate still needs help, the card names the player and shows the objective and count when known. With several teammates, it puts the objective needed by the most nearby players first. Hover for the remaining objectives. **Continue anyway** dismisses the reminder.

In **Level together**, finishing a quest can send you straight to a different pickup. For up to 90 seconds while you stay within 100 yards of completion, the planner also checks nearby teammates before a ride or a walk of at least 150 yards. Short detours stay available. The reminder ends when nobody nearby still reports needing help. A manual priority or catch-up route takes precedence over this additional check.

Try `/questtriage party demo 3 13` to practice a departure. Arwyn needs two more wolf pelts before the boat trip. Choose **Help a teammate** or **Continue anyway**, then **Reset preview** to try the other choice.

Click **Still working** to see remaining counts grouped by objective, three objectives per page. This view includes you and synced teammates, even if they are far away. The labels come from your own quest log. If the labels are unavailable or the objective requirements differ, the panel falls back to player totals. This feature sends no extra messages.

Both layouts start with one party status line and at most one action. Hover the heading for individual counts and outstanding objectives. Click it to open the roster. A missing or outdated report appears in amber. When everyone is ready, the folded heading shows the hand-in destination if known. If the leader is out of range and following a different shared quest without a clear meeting point, click the leader's quest to review it. This leaves your route and pins alone. Party controls hide during combat and return to your chosen view afterward.

**At the quest giver.** With **Level together** or **Follow leader**, look for **Pick up here** while the NPC's quest list is open. The tracker matches the actual offers against nearby teammates' current shared logs. It favors the quest held by the most teammates, then the leader's current quest in a tie. Hover to see the other matches and who has each one. If Next already shows the top pickup, the hint can show a second one. A full quest log prompts a warning. You accept quests through the usual NPC dialogue.

Try `/questtriage party demo 3 14` while solo. Choose **Practice pickup** twice to see the hint advance, then **Reset preview** to repeat.

**After pickup.** For up to 45 seconds after accepting a shareable quest, the tracker can offer a share button when a nearby teammate's current log lacks the quest. Known level requirements and visible prerequisites can suppress the prompt. When you pick up several quests, reminders appear one at a time in acceptance order. Each offer requires a separate click. A one-second pause protects against double-clicks. WoW checks eligibility.

The **?** tooltip and `/questtriage party status` show your session's hand-ins and quest XP while synced, including how many of those quests were still in a teammate's reported log. **Quests ready together** counts each quest once when the tracker sees the party go from unfinished to ready. The initial state and simulated parties are excluded. These totals stay in memory and reset on reload.

**Party quests** lists the most widely shared quests first. The fraction counts ready players among those reporting each quest. Hover for individual progress and to see who is currently routing to that quest. For quests you don't have, the tooltip can explain a level requirement, unfinished prerequisite, full quest log or previous completion. Names come from your client and the bundled catalog. An unknown name appears as a quest ID. A missing entry can mean a hidden or previously completed quest. Use **Share with party** to offer a shareable quest manually. The button checks again that a current shared log still lacks the quest. WoW checks eligibility.

**Choose a quest together.** In Power Leveling with **Level together** enabled, open **Party quests** or use `/questtriage party quests`. Click a quest to review it without changing your route. If your planner can reach it and a teammate has it in a current shared log, choose **Prioritize this quest** or **Route to pickup**. Hover the button for estimated trip time and XP. You still accept and turn in the quest yourself.

The choice temporarily overrides automatic trip ranking, including the search for the fastest level. It applies to your own route. Teammates using **Follow leader** can still follow your recommendation if you're the leader. Choose **Resume automatic route** to cancel. The priority also ends on hand-in, loss of the shared quest or route, leaving Level together, closing the tracker or reloading. Try the controls solo with `/questtriage party demo 3 11`.

**Catch up with a teammate.** If someone is further along a known quest chain, select their quest in **Party quests**. When the planner finds a reachable prerequisite, the preview shows **First finish** and the quest name. If two steps have the same name, look for the quest IDs. Hover **Start catch-up** for the time and XP of the next step only. Click it to follow the chain as each step becomes available. The planner compares travel, objective work and hand-in time when there are several ways to proceed.

Use **Resume automatic route** to stop. The planner also returns to normal if you abandon the active prerequisite or nobody is still reporting the target quest. To practice solo, run `/questtriage party demo 3 10`, choose **Start catch-up**, then try **Stop catch-up** or **Practice hand-in**. This only changes the preview.

Closing the panel keeps objective progress in sync and withdraws your current route and flight suggestions. Combat, raids and chat restrictions pause outgoing updates. After a reload or a blocked sharing request, the addon requests fresh progress when messaging is available. Once a teammate turns sharing off and the stop signal arrives, late quest and route updates from that teammate are ignored until sharing resumes or they leave the party.

**When someone disconnects.** Keep following your own route. Quest Triage clears that player's quest progress, leader directions, flights and hearthstone confirmations when WoW reports them offline. They stay in the roster but cannot hold up a hand-in or count as ready. If everyone else is offline, routine progress updates stop.

When the player comes back, **Syncing** means the tracker is waiting for fresh information. After a short delay, it can request an update automatically. If you see **Stale**, expand the party section and choose **Request update**. The button returns if the player remains silent. You can keep playing throughout.

Practice both outcomes with `/questtriage party demo 3 6` while solo. Choose **Practice reconnect**, then **Receive progress**. Choose **Reset preview** and try **Simulate timeout** followed by **Request update**. The preview sends no messages.

If discovery succeeds but the first sharing request goes unanswered, Quest Triage retries once. A greeting alone never starts quest sharing. If a confirmed teammate's first report goes missing or a log arrives in pieces, the addon can request a replacement. The panel uses the last complete log for up to 50 seconds from receipt. Use `/questtriage party resync` to request an update manually.

The addon sends at most one quest-log page per second. Repeated requests during a transfer queue one replacement. If an unusually large log exceeds 16 pages, the longest entries use quest totals, or just completion status when the totals are too large. Hiding a quest discards any queued transfer containing it.

The visible tracker checks every two seconds for changes in range, connection and travel confirmations. A stale or unknown player cannot hold your route. Coordinated flights require recent confirmation from active participants. Enable **Coordinate hearthstones** separately to share your innkeeper ID and hearthstone cooldown during group planning. A shared hearth requires recent ready confirmations for the same inn from every active participant. Personal teleports stay out of shared routes.

When the leader is ahead on a catalog quest, **Catch up** offers a route to an eligible pickup or the quickest reachable prerequisite. Starting it is optional. **Stop catch-up** returns to your usual recommendations.

**Regrouping.** When WoW reports a synced player out of range, **Meet at…** suggests a location for the leader's current quest if the active participants share it. Quest Triage uses the quest's single known objective location, or the hand-in once everyone is ready. It skips ambiguous locations and quests outside the bundled catalog. Independent mode skips regrouping.

In **Level together**, open **Party quests** and click a shared quest to choose a meeting point even when the leader has no route. Every participant sharing progress needs a current quest log showing that quest. Each player chooses the pin separately. Your route stays unchanged.

Click **Meet at…** to replace your Quest Triage marker with a temporary map and minimap pin. It leaves Blizzard's tracking alone and sends no coordinates. Choose **Clear meeting pin** or right-click the marker to dismiss it. It also clears on arrival or when the meeting no longer applies. Practice with `/questtriage party demo 3 5` to try the controls without placing a real pin.

**Live preview** follows your actual quest counts with fictional teammates. As you earn credit, some simulated players move ahead and others lag behind. **Teammates +1** advances only their simulated progress. If the preview matches your current Next quest, the card labels the simulated advice. Your route and real quest log stay unchanged. The live preview pauses in combat and ends when you group or type `/questtriage party stop`.

Try `/questtriage party demo 3 2` to practice helping teammates. Open **Still working** for the breakdown, then click **Help a teammate** to simulate completion.

The solo demo adds a collapsible **Party preview** below the normal Next card and route. It uses objective totals from an unfinished quest when available, with simulated counts for all players. Scenarios 2, 4–6 and 10–15 let you practice helping a teammate, sharing, regrouping, reconnecting, catching up, changing quest priority, handling a level gap, deciding when to leave, spotting shared pickups and taking a solo break. These actions only update the preview. Click **Exit demo** to return. It sends no messages, never shares a real quest and exits if you enter combat or join a party.

**Where do I report bugs?**
On GitHub: https://github.com/tamuir/QuestTriage/issues. Type `/qt debug`: a window opens with the details already selected. Press Ctrl+C and paste them into your report; that helps a lot.

## Credits

The planner uses Forever quest facts from QuestieDB, travel facts from Polestar and its upstream contributors, and native game observations. Map pins and coordinate conversion use HereBeDragons by Nevcairiel with LibStub and CallbackHandler from Ace3. [Resource review](docs/power-leveling.md) · [Bundled credits](Libs/LICENSES.md) · [GPL-3.0](LICENSE.md)

## Development

- Code: `Core.lua` (decisions, no game API, fully tested), `Api.lua` (reads the game), `Guide.lua` (Questie data, Blizzard quest markers and map pins), `Planner.lua` (Power Leveling trip planner), `Travel.lua` and `Party.lua` (what travel this character has, party coordination), `RouteCatalog.lua` and `TravelCatalog.lua` (bundled quest and transport data; the quest catalog is generated by `tools/build-route-catalog.cjs`), `UI.lua` (panel, events, options), `Locales/` (translations: the English text is the key; tests.lua checks every one), `Libs/` (bundled libraries, unmodified).
- Tests: `sh run-tests.sh` syntax-checks every file and runs `tests.lua` (which also runs the planner tests in `tests/power.lua` and offline multiplayer scenarios in `tests/party.lua`) under Lua 5.1 in Docker. With Lua 5.1 installed locally, run `lua5.1 tests/party.lua --stress` for 384 additional cases covering packet loss, duplication, reordering, temporary restrictions and UI reloads in parties of two to five. Each scenario runs with and without disconnects.
- Releases: add a dated section such as `## [0.5.1] - 2026-11-10` to `CHANGELOG.md` and push; GitHub Actions runs the tests, tags the version, and uploads the zip to GitHub Releases and CurseForge.
