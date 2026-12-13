[Quest Triage](../README.md) / [Player guide](guide.md)

# Leveling together

**For a partner or a party of 2–5.** Each player installs Quest Triage and chooses whether to share progress. You can play together even if your characters have different levels, quest chains or travel options.

[Setup](#set-up-your-party) · [Quest sharing](#pick-up-the-same-quests) · [Routes](#choose-your-next-stop) · [Travel](#meet-up-and-travel) · [Connection help](#connection-help) · [Solo practice](#practice-while-solo)

## Set up your party

Open **Options → AddOns → Quest Triage → Party** and enable **Plan with your party**. To try it first, click **Start preview** while solo and out of combat, then close Options. The preview simulates two teammates and leaves your sharing preference unchanged. Characters that enabled the previous, narrower sharing option need to opt in again. Use the full command `/questtriage` if another addon uses `/qt`.

- **Level together** ranks Power Leveling trips using nearby participants' shared quests and remaining work. For each matching objective, the planner uses the highest count still needed by any nearby participant, including you. If you need five wolves and a teammate needs three, the estimate allows for five. If they need three boars instead, it allows for both targets. When objectives differ between logs, the planner falls back to overall progress. Your XP and level forecast stay personal. The separate near-level search still targets your own level. Players can see different recommendations.
- **Follow leader** prioritizes the leader's current quest when your planner can do it. The leader needs Power Leveling visible to send a current route.
- **Independent** shows progress while keeping your own route and travel options.

![In-game party preview showing the route and Thoran at 6 of 10 Webwood Venom](images/party-trio.png)

*In this three-player preview, you and Arwyn are ready. Thoran needs four more. The route above the roster belongs to your character.*

## Read the tracker

Both layouts start with one party status line and at most one action. Hover the heading for individual counts and outstanding objectives. Click it to open the roster. A missing or outdated report appears in amber. When everyone is ready, the folded heading shows the hand-in destination if known. If the leader is out of range and following a different shared quest without a clear meeting point, click the leader's quest to review it. This leaves your route and pins alone. Party controls hide during combat and return to your chosen view afterward.

Click **Still working** to see remaining counts grouped by objective, three objectives per page. This view includes you and synced teammates, even if they are far away. The labels come from your own quest log. If the labels are unavailable or the objective requirements differ, the panel falls back to player totals. This feature sends no extra messages.

While you work, Power Leveling highlights an objective you and nearby teammates still need. It favors the one shared by the most nearby players. This hint leaves the route and map pin alone. Try it solo on an unfinished quest with `/questtriage party live 3`.

The **?** tooltip and `/questtriage party status` show your session's hand-ins and quest XP while synced, including how many of those quests were still in a teammate's reported log. **Quests ready together** counts each quest once when the tracker sees the party go from unfinished to ready. The initial state and simulated parties are excluded. These totals stay in memory and reset on reload.

## Pick up the same quests

**At the quest giver.** With **Level together** or **Follow leader**, look for **Pick up here** while the NPC's quest list is open. The tracker matches the actual offers against nearby teammates' current shared logs. It favors the quest held by the most teammates, then the leader's current quest in a tie. Hover to see the other matches and who has each one. If Next already shows the top pickup, the hint can show a second one. A full quest log prompts a warning. You accept quests through the usual NPC dialogue.

Try `/questtriage party demo 3 14` while solo. Choose **Practice pickup** twice to see the hint advance, then **Reset preview** to repeat.

**After pickup.** For up to 45 seconds after accepting a shareable quest, the tracker can offer a share button when a nearby teammate's current log lacks the quest. Known level requirements and visible prerequisites can suppress the prompt. When you pick up several quests, reminders appear one at a time in acceptance order. Each offer requires a separate click. A one-second pause protects against double-clicks. WoW checks eligibility.

## Choose your next stop

**Party quests** lists the most widely shared quests first. The fraction counts ready players among those reporting each quest. Hover for individual progress and to see who is currently routing to that quest. For quests you don't have, the tooltip can explain a level requirement, unfinished prerequisite, full quest log or previous completion. Names come from your client and the bundled catalog. An unknown name appears as a quest ID. A missing entry can mean a hidden or previously completed quest. Use **Share with party** to offer a shareable quest manually. The button checks again that a current shared log still lacks the quest. WoW checks eligibility.

**Choose a quest together.** In Power Leveling with **Level together** enabled, open **Party quests** or use `/questtriage party quests`. Click a quest to review it without changing your route. If your planner can reach it and a teammate has it in a current shared log, choose **Prioritize this quest** or **Route to pickup**. Hover the button for estimated trip time and XP. You still accept and turn in the quest yourself.

The choice temporarily overrides automatic trip ranking, including the search for the fastest level. It applies to your own route. Teammates using **Follow leader** can still follow your recommendation if you're the leader. Choose **Resume automatic route** to cancel. The priority also ends on hand-in, loss of the shared quest or route, leaving Level together, closing the tracker or reloading. Try the controls solo with `/questtriage party demo 3 11`.

### Catch up on a quest chain

**Catch up with a teammate.** If someone is further along a known quest chain, select their quest in **Party quests**. When the planner finds a reachable prerequisite, the preview shows **First finish** and the quest name. If two steps have the same name, look for the quest IDs. Hover **Start catch-up** for the time and XP of the next step only. Click it to follow the chain as each step becomes available. The planner compares travel, objective work and hand-in time when there are several ways to proceed.

Use **Resume automatic route** to stop. The planner also returns to normal if you abandon the active prerequisite or nobody is still reporting the target quest. To practice solo, run `/questtriage party demo 3 10`, choose **Start catch-up**, then try **Stop catch-up** or **Practice hand-in**. This only changes the preview.

When the leader is ahead on a catalog quest, **Catch up** offers a route to an eligible pickup or the quickest reachable prerequisite. Starting it is optional. **Stop catch-up** returns to your usual recommendations.

### Different levels in the same party

**Mixed levels and quest chains.** In Level together, a shared quest can earn up to 75% more weight in the trip ranking before travel and extra work are taken into account. The bonus scales with the share of nearby teammates who have the quest and can work on it. If only one of two nearby teammates has it, the bonus is 37.5%. A teammate more than two levels below the quest still contributes to the time estimate, but only counts toward the bonus once ready to hand in or within two levels. The planner uses levels visible in your client. An unknown level leaves the usual shared quest preference in place. A current route alone can confirm a match, but only a current quest log counts as evidence of a missing quest.

Hover the Next card for the group time estimate. For mixed levels, it shows your own XP because rewards can differ. Otherwise it estimates group XP using your reward for each player reporting the quest. Hover a teammate or an entry in **Party quests** to see level warnings and known prerequisites still in progress. An amber level warning is a difficulty estimate. You can still prioritize that quest manually.

Try `/questtriage party demo 3 12` while solo. Click **Practice level-up** to move a simulated teammate from level 14 to 15 on a level 17 quest. Watch the ranking bonus change, then choose **Reset preview** to repeat. This leaves your real quest log and route untouched.

## Before you leave

![Duo preview showing two wolf pelts left for Arwyn before taking the boat](images/party-duo.png)

**Before leaving.** The Next card checks consecutive hand-ins at the same stop. If one nearby teammate still needs help, the card names the player and shows the objective and count when known. With several teammates, it puts the objective needed by the most nearby players first. Hover for the remaining objectives. **Continue anyway** dismisses the reminder.

In **Level together**, finishing a quest can send you straight to a different pickup. For up to 90 seconds while you stay within 100 yards of completion, the planner also checks nearby teammates before a ride or a walk of at least 150 yards. Short detours stay available. The reminder ends when nobody nearby still reports needing help. A manual priority or catch-up route takes precedence over this additional check.

Try `/questtriage party demo 3 13` to practice a departure. Arwyn needs two more wolf pelts before the boat trip. Choose **Help a teammate** or **Continue anyway**, then **Reset preview** to try the other choice.

## Meet up and travel

![Five-player preview with Vela out of range and a suggested meeting spot at Webwood Spider](images/party-five.png)

**Regrouping.** When WoW reports a synced player out of range, **Meet at…** suggests a location for the leader's current quest if the active participants share it. Quest Triage uses the quest's single known objective location, or the hand-in once everyone is ready. It skips ambiguous locations and quests outside the bundled catalog. Independent mode skips regrouping.

In **Level together**, open **Party quests** and click a shared quest to choose a meeting point even when the leader has no route. Every participant sharing progress needs a current quest log showing that quest. Each player chooses the pin separately. Your route stays unchanged.

Click **Meet at…** to replace your Quest Triage marker with a temporary map and minimap pin. It leaves Blizzard's tracking alone and sends no coordinates. Choose **Clear meeting pin** or right-click the marker to dismiss it. It also clears on arrival or when the meeting no longer applies. Practice with `/questtriage party demo 3 5` to try the controls without placing a real pin.

The visible tracker checks every two seconds for changes in range, connection and travel confirmations. A stale or unknown player cannot hold your route. Coordinated flights require recent confirmation from active participants. Enable **Coordinate hearthstones** separately to share your innkeeper ID and hearthstone cooldown during group planning. A shared hearth requires recent ready confirmations for the same inn from every active participant. Personal teleports stay out of shared routes.

## Take a solo break

**Heading to a vendor or trainer?** Expand the party section and click **Go solo · 5 min**. You stay in the group. Once teammates receive the pause, Quest Triage stops asking them to wait for you or follow your route. Your tracker switches to solo planning and clears temporary party priorities, catch-up and meeting pins.

Click **Rejoin party planning** to return early. Otherwise sharing resumes after five minutes, even with the panel closed, once combat and chat restrictions clear. Your saved party mode stays the same. Leaving the group, joining a raid or reloading ends the pause. Turning sharing off cancels automatic return.

When someone pauses or turns sharing off, the other players see **Not sharing** in the expanded roster if at least two players are still synced. The tracker leaves that person out of ready counts and update requests. In a duo, the party section disappears for the remaining player. A missing or expired report still prevents the tracker from declaring everyone ready.

Try `/questtriage party demo 3 15` while solo. Watch **Arwyn's view** change from 2/3 ready to 2/2 when you take a break. Rejoin to see your progress return. Try `/questtriage party demo 2 15` for the duo version.

## Connection help

**When someone disconnects.** Keep following your own route. Quest Triage clears that player's quest progress, leader directions, flights and hearthstone confirmations when WoW reports them offline. They stay in the roster but cannot hold up a hand-in or count as ready. If everyone else is offline, routine progress updates stop.

When the player comes back, **Syncing** means the tracker is waiting for fresh information. After a short delay, it can request an update automatically. If you see **Stale**, expand the party section and choose **Request update**. The button returns if the player remains silent. You can keep playing throughout.

Practice both outcomes with `/questtriage party demo 3 6` while solo. Choose **Practice reconnect**, then **Receive progress**. Choose **Reset preview** and try **Simulate timeout** followed by **Request update**. The preview sends no messages.

Closing the panel keeps objective progress in sync and withdraws your current route and flight suggestions. Combat, raids and chat restrictions pause outgoing updates. After a reload or a blocked sharing request, the addon requests fresh progress when messaging is available. Once a teammate turns sharing off and the stop signal arrives, late quest and route updates from that teammate are ignored until sharing resumes or they leave the party.

If discovery succeeds but the first sharing request goes unanswered, Quest Triage retries once. A greeting alone never starts quest sharing. If a confirmed teammate's first report goes missing or a log arrives in pieces, the addon can request a replacement. The panel uses the last complete log for up to 50 seconds from receipt. Use `/questtriage party resync` to request an update manually.

The addon sends at most one quest-log page per second. Repeated requests during a transfer queue one replacement. If an unusually large log exceeds 16 pages, the longest entries use quest totals, or just completion status when the totals are too large. Hiding a quest discards any queued transfer containing it.

## What the party can see

Leveling history and flight measurements stay on your computer. Quest Triage uses short discovery messages in parties until you decline. Enabling party planning allows the addon to send active quest IDs, objective counts and affordable connections from a nearby flight master through WoW's party addon channel. Other addons in the party can receive that channel. Hidden quests are excluded. Peer progress stays in memory. Each character saves a counter so teammates can recognize delayed updates after a UI reload. Turning sharing off clears local peer data and sends a stop signal when messaging is available.

**Coordinate hearthstones** is a separate opt-in. It shares your innkeeper ID and hearthstone cooldown when planning together. Meeting pins stay local.

## Practice while solo

The solo demo adds a collapsible **Party preview** below the normal Next card and route. It uses objective totals from an unfinished quest when available, with simulated counts for all players. Scenarios 2, 4–6 and 10–15 let you practice helping a teammate, sharing, regrouping, reconnecting, catching up, changing quest priority, handling a level gap, deciding when to leave, spotting shared pickups and taking a solo break. These actions only update the preview. Click **Exit demo** to return. It sends no messages, never shares a real quest and exits if you enter combat or join a party.

**Live preview** follows your actual quest counts with fictional teammates. As you earn credit, some simulated players move ahead and others lag behind. **Teammates +1** advances only their simulated progress. If the preview matches your current Next quest, the card labels the simulated advice. Your route and real quest log stay unchanged. The live preview pauses in combat and ends when you group or type `/questtriage party stop`.

Try `/questtriage party demo 3 2` to practice helping teammates. Open **Still working** for the breakdown, then click **Help a teammate** to simulate completion.

Use `/questtriage party demo 3 2` for three players in scenario 2. Change the first number to any party size from 2 to 5.

| Scenario | What to look for |
| --- | --- |
| 1 | Compare progress bars on an unfinished quest. |
| 2 | Find out who needs help and finish the objective. |
| 3 | See the whole group ready to hand in. |
| 4 | Practice offering a missing quest. |
| 5 | Regroup with a player who is out of range. |
| 6 | Try a reconnect, a timeout and a manual update. |
| 7 | Check what happens when a flight is unconfirmed. |
| 8 | Find the new party leader. |
| 9 | Compare hearthstone cooldowns. |
| 10 | Work through a missing prerequisite. |
| 11 | Prioritize a quest, then resume automatic routing. |
| 12 | See how a level-up affects route priority. |
| 13 | Help a partner or take the boat. |
| 14 | Find shared pickups at a quest giver. |
| 15 | Take a vendor break and see your teammate's view. |

[All party commands](guide.md#commands) · [Report a problem](https://github.com/tamuir/QuestTriage/issues)
