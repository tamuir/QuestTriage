-- Run outside the game: sh run-tests.sh   (not listed in the .toc, so WoW never loads it)
local QT = dofile("Core.lua")
local player = { level = 12, greenRange = 6, xp = 1000, xpMax = 5000, zone = "Durotar" }

local function q(t) t.objectives = t.objectives or {}; return t end
local function has(rows, pat) for _, x in ipairs(rows) do if x.text:find(pat) then return x end end end
local function count(rows, pat) local n = 0; for _, x in ipairs(rows) do if x.text:find(pat) then n = n + 1 end end; return n end
-- A loc at world position (x, y) in yards, measured from a player standing at (0, 0).
local function at(x, y, name, zone)
  return { name = name, zone = zone or "Durotar", wx = x, wy = y, inst = 1, yards = math.floor(math.sqrt(x * x + y * y)) }
end

-- Buckets; "right level" says nothing.
assert(QT.Classify(q{ title = "A", level = 12, isComplete = true }, player) == "turnin")
assert(QT.Classify(q{ title = "B", level = 20 }, player) == "later")
assert(QT.Classify(q{ title = "C", level = 4 }, player) == "drop")
assert(select(2, QT.Classify(q{ title = "R", level = 12 }, player)) == "")
assert(QT.Classify(q{ title = "G", level = 12, isTrivial = true }, player) == "drop")
assert(QT.Classify(q{ title = "H", level = 4, isTrivial = false }, player) == "now")
local b, r = QT.Classify(q{ title = "D", level = 4, upgrade = { name = "Boots", change = "+3 Strength", slot = "feet" } }, player)
assert(b == "now" and r:find("Boots") and r:find("+3", 1, true), r)
assert(QT.Classify(q{ title = "E", level = 12, isFailed = true, upgrade = { name = "X", slot = "feet" } }, player) == "drop")

-- Trainer advice: never a guess, never a wasted trip.
local a, nx = QT.TrainerAdvice(nil, nil, 14)
assert(a == nil and nx == nil)
a, nx = QT.TrainerAdvice({ ready = 0, nextLevel = 16 }, nil, 14)
assert(a == nil and nx == 16)
assert(QT.TrainerAdvice({ ready = 2, nextLevel = 16 }, nil, 14) == "Learn 2 new spells at your class trainer.")
a, nx = QT.TrainerAdvice({ ready = 1, nextLevel = 18 }, { level = 14, left = 0, nextLevel = 16 }, 14)
assert(a == nil and nx == 16)
assert(QT.TrainerAdvice(nil, { level = 14, left = 0, nextLevel = 16 }, 16):find("unlocked"))

-- Directions and travel time (7 yd/s on foot).
assert(QT.Compass(0) == "N" and QT.Compass(math.pi / 2) == "W" and QT.Compass(3 * math.pi / 2) == "E")
assert(QT.Compass(2 * math.pi - 0.1) == "N" and QT.Compass(math.pi / 4) == "NW")
assert(QT.Travel(300) == "<1 min" and QT.Travel(840) == "~2 min" and QT.Travel(5000) == "~12 min")
assert(QT.Short({ yards = 770, dir = "NW", zone = "Durotar" }) == "~2 min NW")
assert(QT.Short({ yards = 10, zone = "Durotar" }) == "here")
assert(QT.Short({ zone = "Mulgore" }) == "Mulgore" and QT.Short(nil) == nil)
assert(QT.Where({ yards = 2520, dir = "W", zone = "The Barrens" }, player) == "The Barrens · ~6 min W")
assert(QT.Where({ yards = 200, dir = "E", zone = "Durotar" }, player) == "<1 min E")

-- Quick fixes come first; trainer, repairs and bags become a short reminder line.
local t = QT.Triage({
  q{ title = "Half done", level = 12, zone = "Durotar", objectives = { { text = "5/10", have = 5, need = 10 } } },
}, player)
local acts, rem = QT.BestActions(t, { bagUpgrade = { name = "Axe", link = "L", change = "+4.2 damage per second" }, durability = 0,
  train = "Learn 2 new spells at your class trainer.", freeSlots = 1, junk = 3 })
assert(acts[1].icon == "repair" and acts[2].kind == "equip" and acts[3].text == "Go do Half done")
assert(#rem == 2 and rem[1]:find("trainer") and rem[2] == "Sell 3 grey items")

-- Batch mode: grab what's near you before leaving; do quests whose objectives sit together.
local hub = QT.Triage({
  q{ title = "Lone", level = 12, questID = 1, loc = at(0, 500, "Far camp") },          -- 500 yd, alone
  q{ title = "Pack A", level = 12, questID = 2, loc = at(700, 0, "Raptors") },        -- 700 yd, clustered
  q{ title = "Pack B", level = 12, questID = 3, loc = at(750, 50, "Raptors") },
  q{ title = "Pack C", level = 12, questID = 4, loc = at(720, -60, "Raptors") },
}, player)
local groups = QT.PickupGroups({
  { questID = 10, title = "Nearby", level = 12, giver = at(100, 0, "Gornek") },
  { questID = 11, title = "Faraway", level = 12, giver = at(0, 2000, "Hermit") },
}, player)
local ba = QT.BestActions(hub, {}, player, groups, { style = "batch" })
assert(ba[1].text == "Pick up Nearby from Gornek", "batch: grab the quest next to you first: " .. ba[1].text)
groups = QT.PickupGroups({}, player)
ba = QT.BestActions(hub, {}, player, groups, { style = "batch" })
assert(ba[1].text:find("^Go do Pack") and ba[1].sub:find("same trip: Pack ., Pack ."), "batch: the cluster beats the closer lone quest")
local sa = QT.BestActions(hub, {}, player, groups, { style = "single" })
assert(sa[1].text == "Go do Lone", "single: just the nearest quest")
-- Single mode: finish what you have before picking up more.
groups = QT.PickupGroups({ { questID = 10, title = "Nearby", level = 12, giver = at(100, 0, "Gornek") } }, player)
assert(QT.BestActions(hub, {}, player, groups, { style = "single" })[1].text == "Go do Lone")
assert(QT.BestActions(QT.Triage({}, player), {}, player, groups, { style = "single" })[1].text == "Pick up Nearby from Gornek")
-- Batch mode says how much is left to grab here.
groups = QT.PickupGroups({
  { questID = 10, title = "One", level = 12, giver = at(100, 0, "Gornek") },
  { questID = 12, title = "Two", level = 12, giver = at(0, 150, "Margoz") },
}, player)
ba = QT.BestActions(hub, {}, player, groups, { style = "batch" })
assert(ba[1].sub and ba[1].sub:find("1 more to do here"), ba[1].sub)

-- Hand-ins: a near one wins; a far one waits until you pass by (batch).
local r2 = QT.Triage({ q{ title = "Close", level = 12, questID = 5, loc = at(300, 0, "Raptor") } }, player)
r2.turnin = { { quest = { title = "Far", questID = 6, loc = at(0, 2000, "Gornek") } } }
assert(QT.BestActions(r2, {}, player, nil, { style = "batch" })[1].text == "Go do Close")
r2.turnin[1].quest.loc = at(0, 200, "Gornek")
local ha = QT.BestActions(r2, {}, player, nil, { style = "batch" })
assert(ha[1].text == "Hand in Far" and ha[1].sub == "to Gornek")

-- Blockers: a quest missing its item sends you to get it first, and says why.
local stone = at(-1000, 0, "Flawed Power Stone", "The Barrens")
stone.x, stone.y = 47.1, 12.4
local seed = q{ title = "The Demon Seed", level = 12, questID = 924, loc = at(-1100, 0, "Altar", "The Barrens"),
  blockers = { { text = "Pick up Flawed Power Stone", how = "Click the Flawed Power Stone", loc = stone } } }
local bt = QT.Triage({ seed }, player)
assert(bt.now[1].reason:find("^First: Pick up Flawed Power Stone%. Click the Flawed Power Stone%."), bt.now[1].reason)
local bb = QT.BestActions(bt, {}, player)
assert(bb[1].text == "Pick up Flawed Power Stone first" and bb[1].icon == "blocker"
  and bb[1].sub == "Click the Flawed Power Stone · needed for The Demon Seed", bb[1].sub)
local br = QT.BuildRows(bt, player, {}, {})
local seedRow = has(br, "The Demon Seed")
assert(seedRow and seedRow.style == "item" and seedRow.icon == "blocker" and seedRow.text:find("needs item"),
  "the blocked quest stays listed with its warning")
assert(seedRow.loc == stone and seedRow.pin == "blocker", "the row points where to get the item, not at the altar")
assert(seedRow.tip[1]:find("^First: Pick up Flawed Power Stone%. Click the Flawed Power Stone%. At: Flawed Power Stone, The Barrens 47%.1, 12%.4"),
  seedRow.tip[1])
-- Blizzard's quest marker has no NPC name: the tooltip says the zone, never "?".
do
  local marker = at(0, 762, nil, "The Barrens"); marker.x, marker.y = 45, 70.7
  local mt = QT.Triage({ q{ title = "Near", level = 12, questID = 70, loc = at(10, 0) },
    q{ title = "Trial", level = 12, questID = 71, loc = marker } }, player)
  local row = has(QT.BuildRows(mt, player, {}, {}), "Trial")
  assert(row and row.tip[1] == "Go to The Barrens 45.0, 70.7 (762 yd)", row and row.tip[1])
end
local firsts = 0
for _, line in ipairs(seedRow.tip) do if line:find("^First:") then firsts = firsts + 1 end end
assert(firsts == 1, "the blocker is explained once, not twice")
-- An item with no known source still says so, instead of pointing somewhere wrong.
local lost = QT.Triage({ q{ title = "Odd", level = 12, questID = 9, loc = at(10, 0),
  blockers = { { text = "Get Strange Key", how = "Questie doesn't know where it comes from" } } } }, player)
local la = QT.BestActions(lost, {}, player)
assert(la[1].text == "Get Strange Key first" and la[1].loc == nil and la[1].sub:find("doesn't know"))
-- The blocker's own pickup isn't listed twice.
local dup = QT.PickupGroups({ { questID = 926, title = "Flawed Power Stone", level = 12,
  giver = at(-1000, 0, "Flawed Power Stone", "The Barrens") } }, player)
assert(not has(QT.BuildRows(bt, player, {}, {}, dup), "^%[12%] Flawed Power Stone"))

-- Pickups: worth doing at your level only; nearest first, then closest to your level; hidden ones gone.
local pg = QT.PickupGroups({
  { questID = 1, title = "A", level = 12, giver = at(100, 0, "Gornek") },
  { questID = 2, title = "B", level = 13, giver = at(100, 0, "Gornek") },
  { questID = 3, title = "C", level = 20, giver = at(10, 0, "Far") },
  { questID = 4, title = "D", level = 12, giver = at(50, 0, "Margoz") },
  { questID = 5, title = "E", level = 12, requiredLevel = 14, giver = at(5, 0, "Early") },
  { questID = 6, title = "F", level = 3, giver = at(5, 0, "Grey") },
  { questID = 7, title = "Stone", level = 12, giver = at(500, 0, "Stone") },
  { questID = 8, title = "Hidden", level = 12, giver = at(1, 0, "Hidden") },
}, player, { [8] = true })
assert(#pg == 3 and pg[1].giver.name == "Margoz" and #pg[2].quests == 2)
local pa = QT.BestActions(QT.Triage({}, player), {}, player, pg, { style = "single" })
assert(pa[1].text == "Pick up D from Margoz" and pa[3].text == "Pick up Stone")

-- Rows: one Next card, its giver not repeated; "Pick up" folds to 3 with a "+N more".
local many = {}
for i = 1, 6 do table.insert(many, { questID = 100 + i, title = "P" .. i, level = 12, giver = at(i * 100, 0, "G" .. i) }) end
local rows = QT.BuildRows(QT.Triage({}, player), player, {}, {}, QT.PickupGroups(many, player))
assert(rows[1].style == "hero" and rows[1].text == "Pick up P1 from G1" and rows[1].sub:find("<1 min"))
assert(not has(rows, "^%[12%] P1"), "the Next step isn't listed again")
assert(rows[1].skips[1].questID == 101 and has(rows, "^%[12%] P2").skips[1].questID == 102, "every pickup row can be skipped")
assert(count(rows, "^%[12%] P") == 3 and has(rows, "%+2 more") and has(rows, "Pick up|r").right == "5" and has(rows, "Pick up|r").folded)

-- "Do now": top 5, grouped by the objective's zone, "(you are here)" on yours, nearest first.
local log = {}
for i = 1, 4 do table.insert(log, q{ title = "Here" .. i, level = 12, questID = i, loc = at(i * 100, 0, "x", "Durotar") }) end
for i = 1, 3 do table.insert(log, q{ title = "There" .. i, level = 12, questID = 10 + i, loc = at(0, 2000 + i * 100, "y", "The Barrens") }) end
table.insert(log, q{ title = "Later", level = 20, questID = 99 })
table.insert(log, q{ title = "Old", level = 3, questID = 98 })
local tb = QT.Triage(log, player)
rows = QT.BuildRows(tb, player, {}, { style = "single" })
assert(rows[1].text == "Go do Here1")
assert(has(rows, "Durotar  %(you are here%)").style == "zone" and has(rows, "^The Barrens").style == "zone")
assert(count(rows, "^%[12%]") == 5 and has(rows, "%+1 more"), "5 shown, Next excluded, 1 more")
assert(has(rows, "Save for later").folded and not has(rows, "^%[20%]"), "Later starts folded")
assert(has(rows, "Drop").folded and not has(rows, "^%[3%]"), "Drop starts folded")
rows = QT.BuildRows(tb, player, {}, { style = "single", expanded = { now = true, later = true, drop = true } })
assert(has(rows, "Save for later").folded==false and has(rows, "Drop").folded==false)
assert(count(rows, "^%[12%]") == 6 and has(rows, "at level 18") and has(rows, "^%[3%] Old  .*grey"))
for _, x in ipairs(rows) do assert(not x.text:find("\n"), "one line per row") end
-- Progress shows as a bar value, not text.
local prog = QT.BuildRows(QT.Triage({ q{ title = "X", level = 12, questID = 1, loc = at(10, 0) },
  q{ title = "Y", level = 12, questID = 2, loc = at(900, 0), objectives = { { text = "3/12 Head", have = 3, need = 12 } } } }, player),
  player, {}, { style = "single" })
assert(has(prog, "Do now").folded==nil, "no minus sign on a static heading")
local yRow = has(prog, "^%[12%] Y")
assert(yRow.progress == 0.25 and not yRow.text:find("3/12"))

-- Next card shows what the step is worth.
local xpRows = QT.BuildRows(QT.Triage({ q{ title = "Big", level = 12, questID = 1, xp = 400, loc = at(10, 0) } }, player), player, {}, {})
assert(xpRows[1].sub:find("%+8%% of level"), xpRows[1].sub)

-- XP summary and stats.
assert(QT.QuestForecast(QT.Triage({ q{ title = "Z", level = 12, xp = 2000 } }, player), player) == "After quest rewards: 2,000 XP to level 13")
assert(QT.QuestForecast(QT.Triage({}, player), player) == "4,000 XP to level 13")
assert(QT.Commas(1234567) == "1,234,567" and QT.Commas(999) == "999")

-- Death: everything waits until you're back at your corpse.
local quest = QT.Triage({ q{ title = "Raptors", level = 12, questID = 1, loc = at(50, 0) } }, player)
local dead = QT.BestActions(quest, {}, player, nil, { death = { ghost = false } })
assert(dead[1].text == "Release your spirit" and dead[1].icon == "death")
local ghost = QT.BestActions(quest, {}, player, nil, { death = { ghost = true, corpse = at(0, 600, "Your corpse") } })
assert(ghost[1].text == "Run back to your corpse" and ghost[1].loc.yards == 600 and ghost[1].kind == "goto")
assert(ghost[2].text == "Go do Raptors", "the quest is still next once you're back")
local close2 = QT.BestActions(quest, {}, player, nil, { death = { ghost = true, corpse = at(0, 30) } })
assert(close2[1].text == "Resurrect at your corpse")
local deadRows = QT.BuildRows(quest, player, {}, { death = { ghost = true, corpse = at(0, 600) } })
assert(deadRows[1].text == "Run back to your corpse" and deadRows[1].key == nil, "death step never becomes the commitment")
assert(has(deadRows, "^%[12%] Raptors"), "the quest stays listed while you run back")

-- Staying on track: the current step keeps going unless another is less than half the effort.
local two = QT.Triage({
  q{ title = "Started", level = 12, questID = 1, loc = at(600, 0) },
  q{ title = "Fresh", level = 12, questID = 2, loc = at(0, 450) },
}, player)
local free = QT.BestActions(two, {}, player, nil, { style = "single" })
assert(free[1].text == "Go do Fresh" and free[1].key == "do:2")
local kept = QT.BestActions(two, {}, player, nil, { style = "single", committed = "do:1" })
assert(kept[1].text == "Go do Started" and kept[1].committed, "commitment beats a slightly closer quest")
for _, e in ipairs(two.now) do -- Fresh is now less than half the effort: switch
  if e.quest.title == "Fresh" then e.quest.loc = at(0, 200) end
end
assert(QT.BestActions(two, {}, player, nil, { style = "single", committed = "do:1" })[1].text == "Go do Fresh")
-- Momentum: a half-done quest beats a slightly closer fresh one, in batch mode too.
local mo = QT.Triage({
  q{ title = "Half", level = 12, questID = 1, loc = at(600, 0), objectives = { { text = "6/12", have = 6, need = 12 } } },
  q{ title = "New", level = 12, questID = 2, loc = at(0, 500) },
}, player)
assert(QT.BestActions(mo, {}, player, nil, { style = "batch" })[1].text == "Go do Half")
-- The Next card carries its key so the panel can remember it.
assert(QT.BuildRows(mo, player, {}, { style = "batch" })[1].key == "do:1")

-- Quest areas: standing inside the game's own boundary means "do it here", never "go somewhere else".
local area = QT.Triage({
  q{ title = "Raptor Thieves", level = 12, questID = 1, loc = at(300, 0), inArea = true,
    objectives = { { text = "5/12 Raptor Head", have = 5, need = 12 } } },
  q{ title = "Closer", level = 12, questID = 2, loc = at(50, 0) },
}, player)
local ar = QT.BuildRows(area, player, {}, { style = "single", committed = "do:2" })
assert(ar[1].text == "Do Raptor Thieves here" and ar[1].here, "inside the area wins, even over the current step")
assert(ar[1].sub:find("^You're in the area") and ar[1].sub:find("nearest <1 min"), ar[1].sub)
assert(ar[1].checklist and ar[1].checklist[1] == "- 5/12 Raptor Head", "objectives show as a checklist on the card")
assert(not has(ar, "^%[12%] Raptor Thieves"), "not listed twice")
-- Compact progress follows the active task and hands the space back when leaving.
do
  local function card(buckets)
    return QT.BuildRows(buckets,player,{}, {style="single",compact=true})[1]
  end
  assert(card(area).sub=="5/12 Raptor Head" and card(area).objectiveProgress==5/12)
  local hunt=q{title="Supplies",level=12,questID=600,loc=at(50,0),inArea=true,
    objectives={{text="Pelts",have=2,need=4},{text="Tusks",have=1,need=2}}}
  local b=QT.Triage({hunt},player)
  assert(card(b).sub=="2 objectives left · 3/6" and card(b).objectiveProgress==0.5)
  hunt.objectives[1].have=4
  assert(card(b).sub=="Tusks · 1/2" and card(b).objectiveProgress==5/6)
  hunt.inArea=false
  assert(card(b).sub==QT.Short(hunt.loc) and card(b).objectiveProgress==5/6)
  hunt.objectives[2].have=2
  assert(not card(b).objectiveProgress)
end
-- Two areas overlapping: one step for both, both left out of the list.
local two2 = QT.Triage({
  q{ title = "Raptor Thieves", level = 12, questID = 1, loc = at(300, 0), inArea = true,
    objectives = { { text = "5/12 Raptor Head", have = 5, need = 12 } } },
  q{ title = "Prowlers", level = 12, questID = 3, loc = at(200, 0), inArea = true,
    objectives = { { text = "0/7 Prowler Claws", have = 0, need = 7 } } },
  q{ title = "Elsewhere", level = 12, questID = 4, loc = at(900, 0) },
}, player)
assert(not QT.BuildRows(two2,player,{}, {style="batch",compact=true})[1].objectiveProgress)
local tr = QT.BuildRows(two2, player, {}, { style = "batch" })
assert(tr[1].text == "Do 2 quests here" and tr[1].key == "area:1,3", tr[1].text)
assert(tr[1].sub:find("Raptor Thieves %(5/12 Raptor Head%)") and tr[1].sub:find("Prowlers %(0/7 Prowler Claws%)"), tr[1].sub)
assert(#tr[1].tip == 2 and not has(tr, "^%[12%] Raptor") and not has(tr, "^%[12%] Prowlers") and has(tr, "^%[12%] Elsewhere"))
-- A quest you're in the area of, but missing its item, still sends you for the item first.
local blockedHere = QT.Triage({ q{ title = "Seed", level = 12, questID = 5, loc = at(10, 0), inArea = true,
  blockers = { { text = "Pick up Stone", loc = at(400, 0, "Stone") } } } }, player)
assert(QT.BestActions(blockedHere, {}, player)[1].text == "Pick up Stone first")

-- Helper quests: one that takes the item you carry is still worth doing; one that gives it is not.
assert(QT.HelperTakes({ [3] = { { 16746 } } }, { 16746 }), "The Warsong Reports: the Scout takes a report")
assert(not QT.HelperTakes({ [3] = { { 1 } } }, { 16746 }) and not QT.HelperTakes({}, { 4986 }), "The Demon Seed: the stone gives it")

-- Hunting areas: go to the nearest real hunting ground, not the nearest stray spawn (your Barrens raptors).
local stray = { density = 1, dist = 80, loc = { name = "stray" } }
local ground = { density = 14, dist = 900, loc = { name = "ground" } }
local smaller = { density = 5, dist = 600, loc = { name = "smaller" } }
assert(QT.PickHuntingArea({ stray, ground }).loc.name == "ground", "a lone spawn is skipped")
assert(QT.PickHuntingArea({ stray, ground, smaller }).loc.name == "smaller", "nearest area with real density wins")
assert(QT.PickHuntingArea({ { density = 1, dist = 700, loc = { name = "Kreenig" } } }).loc.name == "Kreenig",
  "a named mob with one spawn still has a location")
assert(QT.PickHuntingArea(nil) == nil and QT.PickHuntingArea({}) == nil)
-- Better spot: only when clearly denser than where you stand, and within reach.
local hereA = { density = 4, dist = 100, loc = {} }
local better, hd = QT.PickBetterSpot({ hereA, ground })
assert(better == ground and hd == 4)
assert(QT.PickBetterSpot({ hereA, { density = 5, dist = 500, loc = {} } }) == nil, "5 vs 4 isn't worth the walk")
assert(QT.PickBetterSpot({ hereA, { density = 30, dist = 5000, loc = {} } }) == nil, "too far away")

-- Slow spawns: measured from your own progress, never guessed.
assert(QT.SlowCheck(nil, 1000) == nil and QT.SlowCheck({ gains = {} }, 1000) == nil, "not in the area: nothing to judge")
assert(QT.SlowCheck({ enteredAt = 1000, gains = {} }, 1200) == nil, "under 5 minutes: too early to call")
local slow = QT.SlowCheck({ enteredAt = 1000, gains = { 1100, 1400 } }, 1600) -- 2 in 10 min
assert(slow and slow.gains == 2 and slow.minutes == 10)
assert(QT.SlowCheck({ enteredAt = 1000, gains = { 1050, 1150, 1250, 1350 } }, 1600) == nil, "4 in 10 min is fine")
assert(QT.SlowCheck({ enteredAt = 0, gains = { 10, 20, 30, 40, 50, 60 } }, 2000).gains == 0, "only the last 15 min count")
-- A slow quest with a denser spot elsewhere: go there. Without one: do nearby work first.
local slowQ = q{ title = "Raptor Thieves", level = 12, questID = 1, loc = at(20, 0), inArea = true,
  slow = { minutes = 10, gains = 2 }, objectives = { { text = "7/12 Raptor Head", have = 7, need = 12 } } }
slowQ.altLoc = at(0, -900, "Bloodtalon Raptor")
slowQ.altLoc.spawns, slowQ.altLoc.hereSpawns = 18, 6
local sr = QT.BuildRows(QT.Triage({ slowQ }, player), player, {}, {})
assert(sr[1].text == "Try another spot for Raptor Thieves" and sr[1].loc.yards == 900, sr[1].text)
assert(sr[1].sub:find("Slow here: only 2 in 10 min · 18 spawn points there vs 6 here"), sr[1].sub)
slowQ.altLoc = nil
local other = q{ title = "Nearby", level = 12, questID = 2, loc = at(300, 0) }
local sa2 = QT.BestActions(QT.Triage({ slowQ, other }, player), {}, player, nil, { style = "single" })
assert(sa2[1].text == "Go do Nearby" and sa2[2].sub:find("do something nearby and come back"))
local slowRows = QT.BuildRows(QT.Triage({ slowQ, other }, player), player, {}, { style = "single" })
assert(has(slowRows, "Raptor Thieves.*slow"), "the list tags it slow")
do
  slowQ.upgrade={name="Boots",change="+3 Strength",slot="feet"}
  local row=has(QT.BuildRows(QT.Triage({slowQ,other},player),player,{}, {style="single"}),"Raptor Thieves.*slow")
  assert(row.tags:find("slow.*gear") and row.questName=="[12] Raptor Thieves")
  assert(row.text==row.questName.."  "..row.tags)
  slowQ.upgrade=nil
end

-- Saved for later by the player: stays there until the chosen level, or until brought back.
local kolkar = q{ title = "Kolkar Leaders", level = 13, questID = 850, deferred = { untilLevel = 13 } }
local kb, kr, kback = QT.Classify(kolkar, player)
assert(kb == "later" and kback == 13 and kr:find("comes back at level 13"), kr)
assert(QT.Classify(q{ title = "K2", level = 13, deferred = { untilLevel = 12 } }, player) == "now", "back once you reach the level")
local kb2, kr2 = QT.Classify(q{ title = "K3", level = 12, deferred = {} }, player)
assert(kb2 == "later" and kr2:find("Right%-click it to bring it back"), "saved with no level stays until brought back")
assert(QT.Classify(q{ title = "K4", level = 12, isComplete = true, deferred = {} }, player) == "turnin", "a finished quest is still handed in")
local kRows = QT.BuildRows(QT.Triage({ kolkar, q{ title = "K3", level = 12, questID = 851, deferred = {} } }, player),
  player, {}, { expanded = { later = true } })
local kRow, k3Row = has(kRows, "Kolkar Leaders"), has(kRows, "K3")
assert(kRow.saved and kRow.qlevel == 13 and kRow.text:find("at level 13"), "saved row: offers Do it now, shows the level")
assert(k3Row.saved and k3Row.text:find("saved"), "no level: tagged saved")

-- Deaths: dying twice on a quest at your level moves it to Save for later, with the level to come back at.
local died = q{ title = "Kreenig", level = 14, questID = 7, deaths = { count = 2, level = 12 } }
local db, dr, dback = QT.Classify(died, player)
assert(db == "later" and dback == 14 and dr:find("died 2 times") and dr:find("Come back at 14"), dr)
assert(QT.Classify(q{ title = "Once", level = 12, deaths = { count = 1, level = 12 } }, player) == "now", "one death isn't enough")
assert(QT.Classify(q{ title = "Old", level = 12, deaths = { count = 3, level = 10 } }, player) == "now",
  "deaths at a lower level don't count once you've levelled")
assert(select(3, QT.Classify(q{ title = "Easy", level = 11, deaths = { count = 2, level = 12 } }, player)) == 14,
  "come back at least 2 levels higher")
local dRows = QT.BuildRows(QT.Triage({ died }, player), player, {}, { expanded = { later = true } })
local dRow = has(dRows, "Kreenig")
assert(dRow and dRow.text:find("at level 14") and dRow.retry, "later row shows its level and offers a retry")
assert(has(QT.BuildRows(QT.Triage({ q{ title = "Hi", level = 20 } }, player), player, {}, { expanded = { later = true } }),
  "at level 18"), "level-based later still shows its own level")

-- Fight check: honest about what it knows.
local me = { level = 14 }
assert(QT.FightCheck({ name = "Kreenig", level = 16, classification = "normal", canAttack = true }, me)
  :find("level 16 %(%+2%), risky.*Pull it alone and start at full health"))
assert(QT.FightCheck({ name = "Boar", level = 13, classification = "normal", canAttack = true }, me) == nil, "easy: say nothing")
assert(QT.FightCheck({ name = "Boar", level = 14, classification = "normal", canAttack = true }, { level = 14, manaPct = 30 })
  :find("Drink first %(mana 30%%%)"))
assert(QT.FightCheck({ name = "Ogre", level = 15, classification = "elite", canAttack = true }, me):find("needs a group"))
assert(QT.FightCheck({ name = "Boss", level = -1, classification = "normal", canAttack = true }, me):find("Leave it"))
assert(QT.FightCheck({ name = "Guard", level = 30, canAttack = false }, me) == nil, "friendly: nothing")
assert(QT.FightCheck({ name = "Corpse", level = 16, canAttack = true, dead = true }, me) == nil)
local fRows = QT.BuildRows(QT.Triage({}, player), player, {}, { fight = { name = "Kreenig", level = 15, canAttack = true } })
assert(fRows[2].style == "alert" and fRows[2].text:find("Kreenig"), "fight check sits right under the Next card")

-- Prep: heading to a quest above your level says how to get ready, from real data only.
local hard = QT.Triage({ q{ title = "Tough", level = 14, questID = 1, loc = at(50, 0) } }, player)
local hRows = QT.BuildRows(hard, player, { train = "Learn 1 new spell at your class trainer.", durability = 40 }, {})
assert(hRows[1].sub:find("^Hard %(%+2%): train and repair first, start at full health"), hRows[1].sub)
assert(QT.BuildRows(hard, player, {}, {})[1].sub:find("^Hard %(%+2%): start at full health"))
assert(not (QT.BuildRows(QT.Triage({ q{ title = "Fine", level = 12, questID = 1, loc = at(50, 0) } }, player), player, {}, {})[1].sub or "")
  :find("Hard"), "no prep line for quests at your level")

local s = QT.Stats({
  [1] = { result = "done", bucket = "now", accepted = 0, finished = 600 },
  [2] = { result = "done", bucket = "later", accepted = 0, finished = 1200 },
  [3] = { result = "dropped", bucket = "drop" },
  [4] = { bucket = "now" },
})
assert(s.done == 2 and s.dropped == 1 and s.judged == 3 and s.followed == 2 and s.avgMinutes == 15)
assert(#QT.FormatStats(s) == 3)
-- Saved for later, then done once your level caught up: that followed the advice.
s = QT.Stats({ [1] = { result = "done", bucket = "later", last = "now" }, [2] = { result = "done", bucket = "now", last = "later" } })
assert(s.judged == 2 and s.followed == 1, "judged on the advice just before it was finished")

-- Checklist: every objective, done ones checked, so you see what's finished and what's left.
local multi = q{ title = "The Disruption Ends", level = 12, questID = 30, loc = at(100, 0), objectives = {
  { text = "8/8 Razormane Geomancer slain", have = 8, need = 8 },
  { text = "2/8 Razormane Defender slain", have = 2, need = 8 },
  { text = "0/1 Kreenig Snarlsnout's Tusk", have = 0, need = 1 } } }
local cl = QT.Checklist(multi)
assert(#cl == 3 and cl[1]:find("ReadyCheck%-Ready") and cl[1]:find("8/8 Razormane Geomancer slain"))
assert(cl[2] == "- 2/8 Razormane Defender slain" and cl[3] == "- 0/1 Kreenig Snarlsnout's Tusk")
assert(QT.Checklist(q{ title = "None" }) == nil)
local mr = QT.BuildRows(QT.Triage({ multi }, player), player, {}, {})
assert(mr[1].text == "Go do The Disruption Ends" and #mr[1].checklist == 3, "the Next card lists all three")
assert(not (mr[1].sub or ""):find("Geomancer"), "objectives aren't repeated in the subtext")

-- Gear: your exact case. Cloth gloves (+1 Str, +1 Sta, +2 Spi, 17 armor) vs worn mail gloves (68 armor), Warrior 14.
local mailGloves = { RESISTANCE0_NAME = 68 }
local clothGloves = { ITEM_MOD_STRENGTH_SHORT = 1, ITEM_MOD_STAMINA_SHORT = 1, ITEM_MOD_SPIRIT_SHORT = 2, RESISTANCE0_NAME = 17 }
assert(QT.GearUpgrade({ stats = clothGloves, classID = 4, subClassID = 1, equipLoc = "INVTYPE_HAND" },
  { mailGloves }, "WARRIOR", 14) == nil, "cloth is never suggested to a Warrior")
assert(QT.GearUpgrade({ stats = clothGloves, classID = 4, subClassID = 3, equipLoc = "INVTYPE_HAND" },
  { mailGloves }, "WARRIOR", 14) == nil, "even as mail, losing 51 armor for 1 Str + 1 Sta isn't worth it")
local betterMail = { ITEM_MOD_STRENGTH_SHORT = 3, ITEM_MOD_STAMINA_SHORT = 2, RESISTANCE0_NAME = 80 }
local gu = QT.GearUpgrade({ stats = betterMail, classID = 4, subClassID = 3, equipLoc = "INVTYPE_HAND" },
  { mailGloves }, "WARRIOR", 14)
assert(gu and gu.change == "+3 Strength, +2 Stamina, +12 Armor", gu and gu.change)
-- Casters can wear cloth; the same gloves are an upgrade for a mage wearing nothing better.
assert(QT.GearUpgrade({ stats = clothGloves, classID = 4, subClassID = 1, equipLoc = "INVTYPE_HAND" },
  { { RESISTANCE0_NAME = 10 } }, "MAGE", 14).change == "+1 Strength, +1 Stamina, +2 Spirit, +7 Armor",
  "the same cloth gloves are a real upgrade for a mage")
assert(QT.GearUpgrade({ stats = { ITEM_MOD_INTELLECT_SHORT = 4, RESISTANCE0_NAME = 15 }, classID = 4, subClassID = 1,
  equipLoc = "INVTYPE_HAND" }, { { RESISTANCE0_NAME = 10 } }, "MAGE", 14).change == "+4 Intellect, +5 Armor")
-- Empty slots, cloaks, rings and weapons.
assert(QT.GearUpgrade({ stats = clothGloves, classID = 4, subClassID = 3, equipLoc = "INVTYPE_HAND" }, { false },
  "WARRIOR", 14).change == nil, "fills an empty slot")
assert(QT.ArmorOK("WARRIOR", 14, 4, 1, "INVTYPE_CLOAK"), "cloaks are cloth for everyone")
assert(not QT.ArmorOK("WARRIOR", 40, 4, 3, "INVTYPE_CHEST") and QT.ArmorOK("WARRIOR", 40, 4, 4, "INVTYPE_CHEST"), "plate at 40")
assert(QT.GearUpgrade({ stats = { ITEM_MOD_STRENGTH_SHORT = 3 }, classID = 4, subClassID = 0, equipLoc = "INVTYPE_FINGER" },
  { { ITEM_MOD_STRENGTH_SHORT = 5 }, { ITEM_MOD_STAMINA_SHORT = 1 } }, "WARRIOR", 14).index == 2, "replaces the weaker ring")
assert(QT.GearUpgrade({ stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 9.5 }, classID = 2, subClassID = 7, equipLoc = "INVTYPE_WEAPON" },
  { { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 7.2 } }, "WARRIOR", 14).change == "+2.3 damage per second")
-- A two-hander must beat weapon and shield together (Api.lua passes them summed with QT.AddStats).
do
  local axe = { stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 10.9, ITEM_MOD_STAMINA_SHORT = 6, ITEM_MOD_SPIRIT_SHORT = 6 },
    classID = 2, subClassID = 1, equipLoc = "INVTYPE_2HWEAPON" }
  local mace, shield = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 7 }, { RESISTANCE0_NAME = 450, ITEM_MOD_STAMINA_SHORT = 2 }
  assert(QT.GearUpgrade(axe, { mace }, "WARRIOR", 19), "beats the one-hander alone")
  assert(not QT.GearUpgrade(axe, { QT.AddStats(mace, shield) }, "WARRIOR", 19), "but not one-hander plus shield")
  local s = QT.AddStats(mace, shield)
  assert(s.ITEM_MOD_DAMAGE_PER_SECOND_SHORT == 7 and s.RESISTANCE0_NAME == 450 and QT.AddStats(nil, shield).ITEM_MOD_STAMINA_SHORT == 2)
end

-- Hearthstone tip: at an inn far from your bind, suggest it; learn the bind position when you stand at it.
do
  local function inn(yards, wx) return { name = "Innkeeper Boorand", zone = "The Barrens", yards = yards, wx = wx, wy = 0, inst = 1 } end
  local b = { name = "Razor Hill" }
  assert(not QT.HearthTip(b, inn(500, 0), "The Crossroads"), "too far from the inn to be in its town")
  assert(not QT.HearthTip(b, inn(200, 0), "The Crossroads"), "unknown bind position: only speaks at the inn")
  local t = QT.HearthTip(b, inn(30, 0), "The Crossroads")
  assert(t and t.text == "Set your hearthstone here (now Razor Hill)" and t.hearth == "Innkeeper Boorand|The Barrens", "at a different inn")
  assert(not b.wx, "doesn't learn a position from someone else's inn")
  assert(not QT.HearthTip(b, inn(30, 5000), "Razor Hill") and b.wx == 5000, "bound here: silent, and learns the position")
  assert(not QT.HearthTip(b, inn(250, 5500), "Razor Hill Outskirts"), "known bind 500 yd away: fine")
  assert(QT.HearthTip(b, inn(250, 0), "The Crossroads"), "known bind far away: suggests from anywhere in town")
  b.inst = 2
  assert(QT.HearthTip(b, inn(250, 5000), "Somewhere"), "bound on another continent")
  local org = inn(250, 5000)
  org.uiMapId = 1454
  assert(not QT.HearthTip(b, org, "Orgrimmar", function(id) return id == 3567 end), "a mage who can teleport there: silent")
  assert(QT.HearthTip(b, org, "Orgrimmar", function() return false end), "teleport not learned yet: still suggests")
  assert(QT.HearthTip(b, inn(250, 5000), "Somewhere", function() return true end), "no teleport goes to this town")
  local rows = QT.BuildRows({ turnin = {}, now = {}, group = {}, later = {}, drop = {} }, { level = 10 }, {},
    { hearth = t })
  assert(has(rows, "^Set your hearthstone"), "shown in the panel")
end

-- Repairs: with a known vendor, low gear becomes a clickable row (and broken gear a Next step) pointing at it.
do
  local empty = { turnin = {}, now = {}, group = {}, later = {}, drop = {} }
  local vendor = { name = "Gruk", zone = "The Barrens", yards = 300, dir = "SE" }
  local rows = QT.BuildRows(empty, { level = 10 }, { durability = 18, repairAt = vendor }, {})
  local r = has(rows, "^Repair soon")
  assert(r and r.text == "Repair soon (gear at 18%): Gruk" and r.loc == vendor and r.kind == "goto", "repair row")
  assert(not has(rows, "^Also: Repair"), "not also a reminder")
  assert(has(QT.BuildRows(empty, { level = 10 }, { durability = 18 }, {}), "^Also: Repair soon %(gear at 18%%%)"),
    "no vendor known: reminder only")
  local acts = QT.BestActions(empty, { durability = 0, repairAt = vendor }, { level = 10 })
  assert(acts[1].loc == vendor and acts[1].sub == "Broken gear gives you no stats · at Gruk", "broken gear: go to the vendor")
end

-- A quest-starting item in your bags is a free pick-up: it's the Next step.
do
  local empty = { turnin = {}, now = {}, group = {}, later = {}, drop = {} }
  local acts = QT.BestActions(empty, { bagQuest = { questID = 7, name = "Chen's Empty Keg", link = "L" } }, { level = 17 })
  assert(acts[1].text == "Open Chen's Empty Keg" and acts[1].kind == "bags" and acts[1].questID == 7, "open the item")
end

-- The giver's own offer list beats Questie: not offered by them -> marked; offered later -> cleared.
do
  local no = {}
  local starters = { [1] = { 50 }, [2] = { 50, 60 }, [3] = { 70 } }
  QT.MarkOffered(starters, 50, { [2] = true }, no)
  assert(no[1] and not no[2] and not no[3], "only this NPC's quests that it didn't offer")
  QT.MarkOffered(starters, 50, { [1] = true, [2] = true }, no)
  assert(not no[1], "offered now (prerequisite done): back in the list")
end

-- Readability: every text color in Core.lua, the panel palette and the game's yellow and white reach 7:1
-- (WCAG AAA) against the panel even with a white sky showing through it, down to QT.SOLID_ALPHA. Below that the
-- text is outlined in black, so each color must also reach 7:1 against black.
do
  local function lin(c) return c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end
  local function lum(t) return 0.2126 * lin(t[1]) + 0.7152 * lin(t[2]) + 0.0722 * lin(t[3]) end
  local function ratio(a, b) local l1, l2 = lum(a), lum(b); if l1 < l2 then l1, l2 = l2, l1 end; return (l1 + 0.05) / (l2 + 0.05) end
  local colors = { { 1, 0.82, 0, "game yellow" }, { 1, 1, 1, "white" } }
  for h in io.open("Core.lua"):read("*a"):gmatch('"ff(%x%x%x%x%x%x)"') do
    table.insert(colors, { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255, h })
  end
  assert(#colors >= 11, "found the palette")
  local function overSky(alpha)
    local c = QT.PANEL_BG
    return { c[1] * alpha + (1 - alpha), c[2] * alpha + (1 - alpha), c[3] * alpha + (1 - alpha) }
  end
  local function worst(bg)
    local w = 99
    for _, c in ipairs(colors) do w = math.min(w, ratio(c, bg)) end
    return w
  end
  local sky=overSky(QT.SOLID_ALPHA)
  for name,ink in pairs(QT.PANEL_INK) do
    assert(ratio(ink,sky)>=7,name)
    for surface,c in pairs(QT.PANEL_SURFACE) do
      local bg={}
      for i=1,3 do bg[i]=c[i]*c[4]+sky[i]*(1-c[4]) end
      assert(ratio(ink,bg)>=7,name.." on "..surface)
    end
  end
  assert(worst(overSky(QT.SOLID_ALPHA)) >= 7, "plain text at the solid opacity")
  assert(worst(overSky(QT.SOLID_ALPHA - 0.01)) < 7, "QT.SOLID_ALPHA is the lowest that works, so outlines start right away")
  assert(worst({ 0, 0, 0 }) >= 7, "every color against its black outline")
  assert(not QT.NeedsOutline(QT.PANEL_BG[4]), "the default opacity needs no outline")
  assert(QT.NeedsOutline(0.9) and not QT.NeedsOutline(1))
end

-- Timed quests come first, whatever the distance, and say how long is left.
do
  local t = QT.Triage({ q{ title = "Near", level = 12, questID = 80, loc = at(50, 0) },
    q{ title = "Need for a Cure", level = 12, questID = 81, loc = at(4000, 0), timeLeft = 700 } }, player)
  local a = QT.BestActions(t, {}, player)
  assert(a[1].text == "Go do Need for a Cure" and a[1].sub:find("^12 min left"), a[1].text .. " / " .. tostring(a[1].sub))
  -- Finished but not handed in: the timer still runs, so the hand-in comes first too.
  local done = QT.Triage({ q{ title = "Near", level = 12, questID = 80, loc = at(50, 0) },
    q{ title = "Need for a Cure", level = 12, questID = 81, isComplete = true, loc = at(4000, 0), timeLeft = 30 } }, player)
  assert(QT.BestActions(done, {}, player)[1].text == "Hand in Need for a Cure")
  local row = has(QT.BuildRows(QT.Triage({ q{ title = "Near", level = 12, questID = 82, loc = at(10, 0), timeLeft = 30 },
    q{ title = "Need for a Cure", level = 12, questID = 81, loc = at(40, 0), timeLeft = 700 } }, player), player, {}, {}), "Need for a Cure")
  assert(row and row.text:find("12 min left"), "the list shows the timer too")
  assert(QT.TimeLeft(30) == "1 min left" and QT.TimeLeft(61) == "2 min left")
end

-- Inside quest areas with a timer running.
do
  local function timedSet(insideTimed)
    return QT.Triage({ q{ title = "Here", level = 12, questID = 90, loc = at(5, 0), inArea = true },
      q{ title = "Cure", level = 12, questID = 91, loc = insideTimed and at(5, 0) or at(3000, 0), inArea = insideTimed or nil,
        timeLeft = 700 } }, player)
  end
  local away = QT.BestActions(timedSet(false), {}, player)
  assert(away[1].text == "Go do Cure", "a timer elsewhere beats the area you stand in: " .. away[1].text)
  local both = QT.BestActions(timedSet(true), {}, player)
  assert(both[1].text == "Do 2 quests here" and both[1].sub:find("^12 min left"), tostring(both[1].sub))
end

-- Setting "Timed quests first": always (0), under N minutes, or never (-1). The time left always shows.
do
  local t = QT.Triage({ q{ title = "Near", level = 12, questID = 80, loc = at(50, 0) },
    q{ title = "Cure", level = 12, questID = 81, loc = at(4000, 0), timeLeft = 1200 } }, player) -- 20 min left
  assert(QT.BestActions(t, {}, player, nil, { timedFirst = 0 })[1].text == "Go do Cure")
  assert(QT.BestActions(t, {}, player, nil, { timedFirst = 30 })[1].text == "Go do Cure", "20 min is under 30")
  assert(QT.BestActions(t, {}, player, nil, { timedFirst = 15 })[1].text == "Go do Near", "20 min is not under 15")
  local never = QT.BestActions(t, {}, player, nil, { timedFirst = -1 })
  assert(never[1].text == "Go do Near")
  local cure
  for _, a in ipairs(never) do if a.text == "Go do Cure" then cure = a end end
  assert(cure and cure.sub:find("^20 min left"), "never first, but the timer still shows")
end

-- Event quests (Darkmoon Faire): listed with the event's name, never the Next step, even right next to you.
do
  local g = QT.PickupGroups({
    { questID = 60, title = "Small Furry Paws", level = 12, event = "Darkmoon Faire", giver = at(5, 0, "Yebb Neblegear") },
    { questID = 61, title = "Far Away", level = 12, giver = at(0, 3000, "Hermit") },
  }, player)
  local ev
  for _, x in ipairs(g) do if x.event then ev = x end end
  assert(ev and ev.giver.name == "Yebb Neblegear", "the event-only giver is flagged")
  local t = QT.Triage({}, player)
  assert(QT.BestActions(t, {}, player, g)[1].text == "Pick up Far Away from Hermit", "the event quest next to you is skipped")
  local row = has(QT.BuildRows(t, player, {}, {}, g), "Small Furry Paws")
  assert(row and row.text:find("Darkmoon Faire"), "listed, with the event's name")
  assert(row.tip[#row.tip]:find("^Darkmoon Faire event quest"), row.tip[#row.tip])
  local mixed = QT.PickupGroups({ { questID = 62, title = "Normal", level = 12, giver = at(5, 0, "Both") },
    { questID = 63, title = "Event", level = 12, event = "Darkmoon Faire", giver = at(5, 0, "Both") } }, player)
  assert(not mixed[1].event, "a giver with a normal quest too stays on the route")
end

-- Group and PvP quests by tag id, the same in every language (Enum.QuestTag: 41 PvP, 81 Dungeon).
assert(QT.Classify(q{ title = "Kriegshymnenschlucht", level = 12, tagID = QT.PVP_TAG }, player) == "group")
assert(select(2, QT.Classify(q{ title = "WSG", level = 12, tagID = QT.PVP_TAG }, player)):find("battleground"))
assert(QT.Classify(q{ title = "Die Todesminen", level = 12, tagID = 81 }, player) == "group")
assert(QT.Classify(q{ title = "Ogre", level = 12, isElite = true }, player) == "group")
assert(QT.Classify(q{ title = "Plain", level = 12, tagID = 102 }, player) == "now", "an account tag is not a group")

-- Pick-ups: only givers within range, but always the nearest few.
do
  local list = {}
  for i = 1, 6 do table.insert(list, { questID = 70 + i, title = "Q" .. i, level = 12, giver = at(0, i * 1000, "Giver" .. i) }) end
  local g = QT.PickupGroups(list, player)
  assert(#g == 3 and g[1].giver.name == "Giver1" and g[3].giver.name == "Giver3", "far ones dropped, nearest three kept")
  table.insert(list, { questID = 80, title = "Near", level = 12, giver = at(0, 100, "Near") })
  table.insert(list, { questID = 81, title = "Near2", level = 12, giver = at(0, 200, "Near2") })
  table.insert(list, { questID = 82, title = "Near3", level = 12, giver = at(0, 300, "Near3") })
  table.insert(list, { questID = 83, title = "Near4", level = 12, giver = at(0, 400, "Near4") })
  g = QT.PickupGroups(list, player)
  assert(#g == 5 and g[5].giver.name == "Giver1", "everyone within 1500 yd, nothing beyond once there are enough")
end

-- Compact panel: the Next step and its notes, no lists.
do
  local t = QT.Triage({ q{ title = "One", level = 12, questID = 90, loc = at(100, 0) }, q{ title = "Two", level = 12, questID = 91, loc = at(900, 0) } }, player)
  local full, compact = QT.BuildRows(t, player, {}, {}), QT.BuildRows(t, player, {}, { compact = true })
  assert(has(full, "Two") and not has(compact, "Two") and compact[1].style == "hero")
  for _, r in ipairs(compact) do assert(r.style ~= "header", "no section headers in compact") end
end

-- Translations: every German text keeps the English one's format codes in order, every text in the code has a
-- German one, and none is left over from text the code no longer uses.
do
  local function codes(s) local t = {} for c in s:gmatch("%%[%d%.%-]*[dsf%%]") do t[#t + 1] = c end return table.concat(t, " ") end
  local ns = {}
  _G.GetLocale = function() return "deDE" end
  assert(loadfile("Locales/deDE.lua"))("QuestTriage", ns)
  _G.GetLocale = nil
  local used = { Innkeeper = true, Repair = true } -- looked up by Questie's townsfolk kind (Guide.lua: L[kind])
  for _, f in ipairs({ "Core.lua", "Api.lua", "Guide.lua", "UI.lua", "Party.lua", "PartyPanel.lua", "PartySync.lua", "Planner.lua", "Travel.lua" }) do
    local fh = assert(io.open(f))
    local src = fh:read("*a")
    fh:close()
    for _, pat in ipairs({ 'L%["(.-)"%]', "L%['(.-)'%]" }) do
      for k in src:gmatch(pat) do used[k] = true; assert(ns.L[k], "no German for: " .. k) end
    end
  end
  for k, v in pairs(ns.L) do
    assert(used[k], "German for text the code no longer uses: " .. k)
    assert(codes(k) == codes(v), "format codes differ: " .. k)
  end
  -- The whole panel builds in German.
  local DE = assert(loadfile("Core.lua"))("QuestTriage", ns)
  local t = DE.Triage({ q{ title = "Eins", level = 12, questID = 1, loc = at(700, 0, "Raptoren") },
    q{ title = "Zwei", level = 14, questID = 2, loc = at(720, 30, "Raptoren"), xp = 1200 },
    q{ title = "Fertig", level = 12, questID = 3, isComplete = true, loc = at(50, 0, "Gornek") } }, player)
  local rows = DE.BuildRows(t, player, { train = "x", durability = 20, freeSlots = 1, junk = 2 }, {},
    DE.PickupGroups({ { questID = 9, title = "Neu", level = 12, giver = at(100, 0, "Gornek") } }, player))
  assert(rows[1].text == "Fertig abgeben" and has(rows, "^Außerdem: "), rows[1].text)
  assert(DE.Commas(12345) == "12.345" and DE.Short({ yards = 770, dir = "O" }) == "~2 Min. O")
  _G.QuestTriage = QT -- loading Core again replaced it
end

do
  local a = q{ title = "Elite", level = 12, suggestedGroup = 3, shared = 1 }
  assert(QT.Classify(a, player) == "group")
  a.shared = 2
  assert(QT.Classify(a, player) == "now")
  a.tagID = 81
  assert(QT.Classify(a, player) == "group")
  local near = q{ title = "Near", questID = 1, loc = at(0, 450), xp = 900 }
  local far = q{ title = "Far", questID = 2, loc = at(800, 0), xp = 1900 }
  local function nextID() return QT.BestActions(QT.Triage({ near, far }, player), {}, player)[1].questID end
  assert(nextID() == 2)
  far.xp = 900
  assert(nextID() == 1)
  far.shared = 3
  assert(nextID() == 2)
  near.isComplete, near.xp, far.xp = true, 3000, 1000
  local buckets = QT.Triage({ near, far }, player)
  local row = has(QT.BuildRows(buckets, player, {}, {}), "After 1 hand%-in: 1,000 XP to level 13")
  assert(row and row.forecast.earned == player.xp and row.forecast.cap == player.xpMax)
  assert(row and row.forecast.needed == 4000 and row.forecast.level == 13)
  assert(row.forecast.turnin.xp == 3000 and row.forecast.turnin[1].title == "Near")
  assert(row.forecast.now.xp == 1000 and row.forecast.now[1].title == "Far")
  far.xp = nil
  assert(QT.QuestForecast(buckets, player) == "After quest rewards: 1,000 XP to level 13")
  near.xp = 4000
  assert(select(2, QT.QuestForecast(buckets, player)) == true)
  assert(#QT.BuildRows(buckets, player, { freeSlots = 1 }, { compact = true }) == 1)
  local s = {}
  QT.UpdatePace(s, 12, 4900, 5000, 10)
  QT.UpdatePace(s, 12, 50, 5000, 11)
  QT.UpdatePace(s, 13, 50, 6000, 70)
  assert(QT.LevelPace(s, 70) == nil)
  QT.UpdatePace(s, 13, 100, 6000, 130)
  local recent, average, eta = QT.LevelPace(s, 130)
  assert(s.total == 200 and recent == 6000 and average == 6000 and eta == 59)
end

-- Exercise the actual Forever reader. A protected or unchecked range must never promote an elite.
do
  local secret, combat, raid, checks = {}, false, false, 0
  local function noop() end
  local ns = { QuestBlockers = noop, QuestLocation = noop }
  local client = setmetatable({
    InCombatLockdown = function() return combat end,
    IsInRaid = function() return raid end,
    UnitExists = function() return true end,
    UnitIsConnected = function() return true end,
    UnitIsDeadOrGhost = function(unit) return unit == "party4" end,
    UnitInRange = function(unit)
      if unit == "party2" then return secret, true end
      return true, unit ~= "party3"
    end,
    issecretvalue = function(value) return value == secret end,
    GetQuestLogRewardXP = function(id) assert(id == 72); return 900 end,
    C_QuestLog = {
      GetNumQuestLogEntries = function() return 1 end,
      GetInfo = function() return { questID = 72, title = "Elite", level = 12, suggestedGroup = 2 } end,
      GetTimeAllowed = noop,
      IsUnitOnQuest = function(unit, id)
        assert(unit == "party1" and id == 72)
        checks = checks + 1
        return true
      end,
    },
  }, { __index = _G })
  local reader = assert(loadfile("Api.lua"))
  setfenv(reader, client)
  reader("QuestTriage", ns)
  local quest = ns.ReadQuestLog()[1]
  assert(quest.shared == 1 and quest.xp == 900 and QT.Classify(quest, player) == "now")
  combat = true
  assert(ns.ReadQuestLog()[1].shared == 0)
  combat, raid = false, true
  assert(ns.ReadQuestLog()[1].shared == 0 and checks == 1)
end

assert(loadfile("tests/party.lua"))()
assert(loadfile("tests/power.lua"))(QT)
assert(loadfile("tests/refresh.lua"))(QT)
assert(loadfile("tests/pins.lua"))(QT)
print("all tests passed")
