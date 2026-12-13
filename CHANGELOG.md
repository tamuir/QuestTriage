# Changelog

## [Unreleased]

- Disconnects clear outdated quest progress and travel advice. The tracker shows **Offline**, then **Syncing** on return. If progress stays **Stale**, use **Request update**. Practice both outcomes with `/questtriage party demo 3 6`.
- Teammates who pause or turn sharing off appear as **Not sharing** in an active roster. The ready count adjusts without awarding a shared completion. Preview both sides of a break with `/questtriage party demo 3 15`.
- **Go solo · 5 min** pauses party planning and sharing for a quick errand. Click **Rejoin party planning** to return early. Practice with `/questtriage party demo 3 15`.
- **Pick up here** highlights quests the current NPC offers that nearby teammates already have. Hover to see who has each quest. Practice solo with `/questtriage party demo 3 14`.
- Picking up several quests keeps their manual share reminders in order. A double-click can no longer offer the next quest by accident.
- In **Level together**, the Next card checks who still needs help before you leave a recently completed objective for another trip. Try **Help a teammate** and **Continue anyway** in `/questtriage party demo 3 13`.
- The party roster stays folded until you open it. A short prompt lets you offer a new pickup manually. Party controls hide during combat.
- See the hand-in destination when everyone is ready, review a separated leader's quest and check **Quests ready together** in the session recap.
- **Level together** now scales each quest's ranking bonus by nearby teammates' progress and levels. Ready hand-ins still count. The planner reads levels locally and sends no extra messages.
- Hover the Next card for group time and personal XP in mixed-level parties. Party tooltips highlight difficult quests and prerequisites still in a teammate's log. Try `/questtriage party demo 3 12` to simulate a level-up.
- In **Level together**, choose a shared quest in **Party quests** to pin a meeting point without a leader route. Clear it from the panel or try the controls solo with `/questtriage party demo 3 5`.
- **Party quests** now lets you catch up with any teammate in **Level together**. Preview the next reachable prerequisite and its estimated time and XP. Quest IDs distinguish steps with matching names. Practice solo with `/questtriage party demo 3 10`.
- Catch-up compares travel, objective work and hand-in time when choosing between prerequisites. Abandoning the active step or losing the last current report for the target ends a manual catch-up route.
- In **Level together**, open **Party quests** to prioritize a reachable shared quest or route to its pickup. **Resume automatic route** cancels the choice. Try the controls solo with `/questtriage party demo 3 11`.
- Party quest tooltips show who is routing to each quest and explain known pickup blockers on your character. Quest names are resolved locally.

- Party advice reacts sooner when a teammate moves out of range, disconnects or loses an affordable flight. An update received during route planning now waits for the planner to finish.
- Party sync recovers from lost initial requests, interrupted transfers and unusually large logs. Repeated requests no longer restart a transfer on its first page. Old or malformed updates cannot replace a newer complete report without a valid reset.
- Hiding a quest discards queued progress containing it. **Share with party** rechecks that a teammate still needs the offer before asking WoW to share it.

- The live party preview keeps the objective hint short and hides it when you expand the full breakdown.
- **Level together** now compares what each nearby player still needs for each objective. Hover the Next card to see estimated extra time for teammates. Your own XP and leveling forecast stay personal.
- Delayed quest and route reports no longer bring back a player who stopped sharing. Party sync retries a blocked sharing request after combat or chat restrictions end.

- Quest rows now size the travel column to fit visible labels and wrap long titles and status tags. The party help preview shows a single **Help a teammate** button.

- Compact mode tracks current quest progress and keeps your chosen leveling stat when a route estimate is available. A thin gold highlight marks progress and hand-ins. Teal signals full party readiness.
- Power Leveling highlights objectives you still share with nearby teammates. The folded compact party view prioritizes one coordination action and flags missing reports. No additional party messages are needed.
- The compass skips repeated rotation updates when the bearing stays the same.

- Open `/qt options` for routing, tips and vendor settings. **Panel** and **Party** now have their own pages. **Party → Start preview** simulates two teammates without changing your sharing preferences.

- The tracker has a dark slate background, clearer section controls and a gold highlight for your current route stop. In Power Leveling, the Next card separates the action from the quest title and shows live walking distance under the compass. Compact mode keeps the destination on the card. Opening the route or a quest section reuses the current plan.
- Party progress uses teal bars and labels. Missing quests and stale reports stand out in amber. Try the shorter sharing preview with `/questtriage party demo 3 4`.

- The panel uses equal side margins when its contents fit. Quest rows, progress bars and party controls reclaim the space reserved for the scrollbar as soon as it disappears.

- Click **Still working** for remaining counts by objective, or hover the folded party heading. Labels come from your quest log and require no extra messages.
- Before leaving for a shared hand-in, the Next card checks each quest at that stop and highlights the objective needed by the largest number of nearby teammates. Try it solo with `/questtriage party demo 3 2`.

- Power Leveling points to the objective inside a quest area and includes the walk back in its estimate. The Next card shows the target, single-objective count and distance.
- Two nearby quests can share a return trip to the same NPC, including quests with multiple objective stops. The planner checks whether to pick up one or both before leaving and respects available quest log space.
- Removed duplicate single pickups and cross-continent suggestions from the Power Leveling pickup list.
- Reduced planner work by checking active quests and live offers when Questie is ready and reusing travel calculations within each refresh.

- Party progress reconnects after a UI reload and requests a fresh quest log if an update arrives incomplete. Delayed messages no longer roll back recent progress.
- Closing Power Leveling withdraws your quest and flight directions while objective updates continue. A follower in combat can discard withdrawn directions without sending a reply.
- Regroup at a shared objective or hand-in when a teammate is out of range. Click **Meet at…** for a temporary map and minimap marker. No position messages are sent.
- Try `/questtriage party demo 3 5` to practice regrouping solo. The help, sharing and catch-up scenarios also respond to clicks.
- Switching compact mode resets scrolling and immediately redraws the current route. Party details fold when you switch to compact. Expand them separately with the party heading.
- Hover the folded party heading for objective counts. Readiness appears only when everyone reports the current quest.
- The help tooltip and `/questtriage party status` include your hand-ins and quest XP earned while synced. These totals reset on reload.

- Try `/questtriage party live 3` while solo to see simulated teammates react to real objective progress. The regular Next card keeps your route and labels preview advice.
- Compare party quests with `/questtriage party quests`. Shared quests appear first. Inspect a quest before offering it manually.
- Power Leveling estimates nearby group rewards and remaining work separately from your personal XP. The Next card can suggest helping before departing for a hand-in.
- Added opt-in party progress, per-objective counts, manual quest sharing and help reminders for nearby teammates. Previous sharing users must opt in again.
- Choose Level together, Follow leader or Independent. Power Leveling can favor nearby shared quests without forcing a distant leader stop.
- Preview two to five players solo with `/questtriage party demo 3`. Explore ten scenarios under the normal Next card or use `/questtriage party stop` to exit.
- Added optional catch-up routing through quest prerequisites and a separate opt-in for shared hearthstone readiness.
- Added bounded party messages, hidden-panel progress updates, stale data cleanup and offline multiplayer tests.

## [0.6.4] - 2026-12-12

- Reduced [frame freezes near level-up](https://github.com/tamuir/QuestTriage/issues/2) with large quest logs. Power Leveling reuses travel calculations and spreads longer searches across frames. Changing targets updates the fight warning without recalculating your route.
- Grey quests in your log can still compete if they pay at least 1% of a level. The planner also gives less weight to sticking with a long trip when a faster option appears.
- Pickup cards show the distance to the giver, quest count, total XP and estimated trip time. When the trip earns at least 10% more XP per minute than the best closer quest in your log, the card shows the difference. Hover for both rates.
- A clickable reminder appears within 250 yards of a flight master whose connections you haven't confirmed, even if your current route doesn't need a flight.
- World map markers are smaller and fade as your cursor approaches. Hold Alt to see and click through Quest Triage markers. Minimap markers keep their original size.
- `/qt debug` now shows planner timings, objective progress and XP per minute for the selected trip and individual quests.

## [0.6.3] - 2026-11-27

- The "Gear suggestions" setting is now "Equip suggestions" and only stops suggestions to equip items already in your bags. Quests whose reward is an upgrade, and the best-reward hint in chat, show again.

## [0.6.2] - 2026-11-27

- New setting "Gear suggestions" (on by default): turn it off and Quest Triage no longer suggests equipping items from your bags, notes quests whose reward is an upgrade, or names the best reward in chat.
- Fixed nearby quests dropping out of the route as "slow": the hunting clock ran anywhere within 300 yards of the quest marker, even at the quest giver. It now runs only inside the quest area.
- Fixed quests whose helpers take an item you carry (The Warsong Reports): the helpers were hidden while you carried it, and named as the way to get it when you didn't. Power Leveling no longer counts their several stops as one short trip.
- `/qt debug` shows your level, XP and route, and why each quest is or isn't in the running.

## [0.6.1] - 2026-11-23

- Reduced periodic stutter from the open panel. Waypoint arrival checks still run every two seconds. Full quest and route refreshes follow game events, movement, and a slower timer for time-sensitive advice.

## [0.6.0] - 2026-11-20

- Power Leveling: a new leveling style, now the default. It plans whole trips (pick up, objectives, travel, hand-in) from where you stand, using 970 bundled quests from levels 1–60, so it works with an empty quest log and without Questie. Profiles still on the old Batch default switch once; pick another style in Settings any time.
- Near the next level it compares ready hand-ins with nearby work that covers the XP gap, and picks the trip that levels you soonest.
- Travel: boats, zeppelins, the tram, portals, flight paths you know (and ones worth learning), hearthstone and class teleports. Flight times are measured from your own flights.
- The compact panel shows the next action, time to level and the XP left after the current hand-in. New setting "Compact leveling stat": time to level, XP per hour or quests to level. **+** turns the Next step into a plan card: the route hangs off it as a numbered stepper, one line per stop with the XP it pays. Stops you finish this level get a check (only once the game confirms it), the current one is solid gold, travel is a small ring. Folded it shows the last stop done, the current and the next; the footer gives the time to level and opens ten at a time (mouse wheel scrolls), click again to fold. NPCs, coordinates and every step are in the tooltip.
- New commands: `/qt power`, `/qt route` (copy the itinerary), `/qt route bands` (zones by level band for your race and faction), `/qt route 21` (preview trips for a level).
- Party coordination, off by default: `/qt party on` lines up your group on the leader's quest and shared flights. It sends quest IDs, remaining credits and known flight connections to your party only.
- `/qt stats` adds recent XP per hour, time to level and how fast objective credits come in.

## [0.5.9] - 2026-11-19

- Closed the panel? Bring it back from the minimap's addon menu (right-click there opens the options), or set a key in Options > Keybindings > AddOns. Closing it now says how.
- The panel is held by its top edge: it grows downward and the Next card no longer jumps when the list changes.
- The scrollbar only shows when there's something to scroll.
- "Directions need Questie" no longer flashes at every login while Questie starts up, and an unsupported Questie version now says so.
- Map pin tooltips no longer say "Based on: Click the …".
- `/qt stats` judges a quest by the advice just before you finished it: one saved for later and done once your level caught up counts as following the advice.
- `/qt debug` shows how long each refresh takes.
- Deutsch: Quest Triage is now in German on a German client. Anything not translated yet shows in English.
- Group, dungeon and PvP quests are recognised in every language. Battleground quests (like Battle of Warsong Gulch) now sit in Needs a group instead of Do now.
- Directions without Questie: the arrow and map pins follow Blizzard's own quest markers, hand-ins included. Questie still adds quests to pick up, turn-in NPC names, missing items and hunting spots.
- Compact panel: the new - button folds the panel to just the Next step; + brings the lists back. Also a setting, "Compact panel".
- Pick up lists quest givers within about 3½ minutes' walk, plus always the nearest three, instead of every giver on the continent.
- New key binding "Go to the next step": does what clicking the Next card does.
- Skip a pickup: right-click any quest to pick up, the Next step included, and choose "Skip <quest>". A giver with several quests lists each one. `/qt unhide` brings them back, and a skipped quest you take anyway shows up again.
- At the quest reward window, Quest Triage names the choice that's a clear upgrade for you, in chat. It never picks for you.

## [0.5.8] - 2026-11-16

- Hearthstone tips skip a city your mage can already teleport to: no need to spend your hearthstone on it.

## [0.5.7] - 2026-11-13

- Timed quests (like Need for a Cure) come first: while the timer runs, the Next step is that quest or its hand-in, whatever else is nearby, and it shows the minutes left. New setting "Timed quests first": always (default), only under 30, 15 or 5 minutes left, or never.
- Event quests (Darkmoon Faire and other holidays) show in Pick up with the event's name, but never become the Next step: they're off your leveling route. Event hand-ins you don't carry the items for are left out.
- New setting "Background opacity" (20% to 100%): see more of the game through the panel. Below 95% every letter gets a dark outline, so the text stays readable over bright skies and snow.
- The setting "Suggest where to set your hearthstone" is now called "Hearthstone tips" (the old name was cut off in the options window).
- New setting "Open the map when pinning": turn it off and clicking a step just sets the pin (map, minimap and navigation arrow) without opening the map.

## [0.5.6] - 2026-11-13

- `/qt debug` opens a window with the details already selected: press Ctrl+C and paste them into a bug report. It includes your Quest Triage and Questie versions.

## [0.5.5] - 2026-11-13

- Fixed Questie errors ("iconData is nil") when hovering Questie's map icons while a Quest Triage pin was set. Quest Triage now ships its own copy of the HereBeDragons map library instead of sharing Questie's, so Questie never sees our pins.
- Map pins and distances no longer need Questie to be loaded.
- Quest tooltips no longer say "Go to ?" for spots from Blizzard's quest marker: they name the zone.

## [0.5.4] - 2026-11-13

- Fixed Lua errors that started around level 10 with class quests (and other quests not tied to a zone). The errors stopped the panel from refreshing, so clicking a quest no longer pinned it on the map.

## [0.5.3] - 2026-11-10

- Two-handed weapons are compared against your weapon and shield (or off-hand) together, so tanking with a shield no longer gets a two-hander pushed at you.
- Right-click an Equip step and choose "Don't suggest this item" to silence it. `/qt unhide` brings hidden items back.

## [0.5.2] - 2026-11-09

- Quest locations follow Blizzard's own quest marker (the spot inside the blue quest area on your map) instead of a spot worked out from Questie's spawn points. Questie's spawn points are only used for quests Blizzard doesn't mark.

## [0.5.1] - 2026-11-09

- Save any quest for later from the right-click menu: until a level you pick (it comes back on its own) or until you bring it back with "Do it now".
- Quest items in your bags: an item that starts a quest you don't have yet (like Chen's Empty Keg) becomes the Next step. Click to open your bags; right-click the step to hide it.
- Pick-ups trust the quest giver over Questie: when you talk to an NPC, quests Questie lists for them that they don't offer yet (follow-ups whose earlier quest you haven't done) leave the list until they're offered or you level up.
- Nearest repair vendor: when your gear drops below 25% (or breaks), it names the closest repair vendor with distance; click to pin it.
- Hearthstone tip: in a town far from where your hearthstone is set, it suggests setting it at the inn there. Right-click to skip that inn, or turn tips off in settings.
- Share a quest with your party from the right-click menu (shown when you're in a group and the quest can be shared).

## [0.5.0] - 2026-11-08

- Death handling: release, run back to your corpse with the arrow, resurrect; the route resumes where you left off.
- Two deaths on a quest at the same level move it to Save for later with a come-back level ("Try it again now" brings it back).
- The route stays on track: it sticks with the current step and favours quests you've started.
- Honours the game's quest areas: inside the white boundary the card says "do it here"; overlapping areas become one step.
- Points to real hunting grounds instead of stray spawns; detects slow spawns from your own kills and suggests a denser spot.
- Quests that need an item first say where and how to get it, with two map markers; helper quests stop being offered once you have the item.
- Map pins keep Blizzard's navigation and add a Quest Triage block to its tooltip; stale pins clear themselves; `/qt debug` explains every pin.
- Next card shows a checklist of all objectives.
- Fight check when you target a monster; prep line for quests above your level.
- Gear is judged on real stats per class with an armor-type check (no more cloth for Warriors).
- Auto-sell gray items at vendors (option).
- Better contrast: every text color reaches 7:1.

## [0.4.0] - 2026-11-08

- Next card with a live arrow and travel time; route by distance with Batch and One-at-a-time styles.
- Pick-ups from Questie, quest blockers, branded map pins, right-click menu, combat fade, options panel.

## [0.3.0] - 2026-11-08

- Directions from Questie: nearby quest givers, objective and turn-in locations, map pins.

## [0.2.0] - 2026-11-08

- Next step line, gear upgrades from quest rewards and bags, trainer reminders, automatic progress tracking (`/qt stats`).

## [0.1.0] - 2026-11-08

- First version: sorts the quest log into Turn in, Do now, Needs a group, Save for later and Drop.
