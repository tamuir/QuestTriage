-- Power Leveling: score complete pickup/work/hand-in trips, then try bundling two trips.
local _, QT = ...
local L = QT.L
local huge = math.huge
local SWITCH_SECONDS = 8
local floor, sqrt = math.floor, math.sqrt

function QT.LevelBand(level)
  local first = level <= 10 and 1 or floor((level - 1) / 5) * 5 + 1
  return first, first == 1 and 10 or first + 4
end

function QT.LegDistance(a, b)
  if not (a and b and a.wx and b.wx and a.inst and a.inst == b.inst) then return huge end
  return sqrt((a.wx - b.wx)^2 + (a.wy - b.wy)^2)
end

-- Only the panel schedules work. Direct planner calls (including previews)
-- stay synchronous. A newer refresh invalidates any outstanding continuation.
function QT.NewPlannerRunner(clock, defer, budget)
  local runner = {runs=0, cancelled=0, total=0, max=0, peakSlice=0}
  function runner.cancel()
    if runner.active then
      runner.active = nil
      runner.cancelled = runner.cancelled + 1
    end
  end
  function runner.start(work, complete)
    runner.cancel()
    local started, sliceStart, goalStart
    local elapsed, slices, goal = 0, 0, 0
    local function checkpoint(phase)
      local now = clock()
      if phase == "goal" then goalStart = elapsed + now - sliceStart end
      if phase == "done" then goal = elapsed + now - sliceStart - goalStart end
      if now - sliceStart >= budget then coroutine.yield() end
    end
    local task = coroutine.create(function() return work(checkpoint) end)
    runner.active = task
    local function resume()
      if runner.active ~= task then return end
      sliceStart = clock()
      started = started or sliceStart
      local ok, plan = coroutine.resume(task)
      local now = clock()
      local duration = now - sliceStart
      runner.peakSlice = math.max(runner.peakSlice, duration)
      elapsed, slices = elapsed + duration, slices + 1
      if not ok then runner.active = nil; error(plan, 0) end
      if coroutine.status(task) ~= "dead" then
        defer(resume)
        return
      end
      runner.active = nil
      runner.runs, runner.total = runner.runs + 1, runner.total + elapsed
      runner.last, runner.max = elapsed, math.max(runner.max, elapsed)
      runner.slices, runner.goal = slices, goal
      complete(plan, now - started - elapsed)
    end
    resume()
  end
  return runner
end

-- Index nearby departures once per planning pass. A flight into Ratchet can connect to
-- the boat, for example, without repeatedly comparing every pair for every quest.
local function network(travel)
  local departures, connections = {}, {}
  local once, seen = {}, {}
  for i, edge in ipairs(travel.edges) do
    if edge.once and not seen[edge.once] then
      once[#once+1], seen[edge.once] = edge.once, true
    end
    if edge.from then
      local list = departures[edge.from] or {}
      departures[edge.from] = list
      table.insert(list, i)
    end
  end
  for _, edge in ipairs(travel.edges) do
    if travel.checkpoint then travel.checkpoint() end
    if not connections[edge.to] then
      local links = {}
      for loc, rides in pairs(departures) do
        local walk = QT.LegDistance(edge.to, loc)
        if walk < 1500 then
          for _, nextRide in ipairs(rides) do
            table.insert(links, {index = nextRide, seconds = walk / travel.speed})
          end
        end
      end
      connections[edge.to] = links
    end
  end
  return {edges = travel.edges, speed = travel.speed, connections = connections, money = travel.money or huge,
    freeSlots = travel.freeSlots,
    checkpoint = travel.checkpoint, once = once, legs = {}, trips = {}, departures = {}, arrivals = {}}
end

-- All caches belong to this search. Index by exact remaining fare and the set of
-- spent abilities in network order, independent of the order they were used.
local function stateCache(travel, states, used)
  local money = used and used.money or travel.money
  local cache = states[money]
  if not cache then cache = {}; states[money] = cache end
  if used then
    for i, key in ipairs(travel.once) do
      if used[key] then
        if not cache[i] then cache[i] = {} end
        cache = cache[i]
      end
    end
  end
  return cache
end

-- Walking times are independent of fare and cooldowns. Index by ride so
-- transfers use the same arrival times as direct rides.
local function walkTimes(travel, place, cache, endpoint)
  local times = cache[place or false]
  if not times then
    times = {}
    for i, edge in ipairs(travel.edges) do
      local stop = edge[endpoint]
      times[i] = stop and QT.LegDistance(place, stop) / travel.speed or 0
    end
    cache[place or false] = times
  end
  return times
end

local function findLeg(a, b, travel, used)
  local seconds = QT.LegDistance(a, b) / travel.speed
  local best, transfer
  if seconds <= 8 then return seconds end
  local outgoing = walkTimes(travel, a, travel.departures, "from")
  local incoming = walkTimes(travel, b, travel.arrivals, "to")
  for i, edge in ipairs(travel.edges) do
    if (not edge.once or not used[edge.once]) and (edge.fare or 0) <= used.money then
      local arrival = outgoing[i] + edge.seconds
      if arrival < seconds - 8 then
        local t = arrival + incoming[i]
        if t < seconds - 8 then seconds, best, transfer = t, edge, nil end
        for _, link in ipairs(travel.connections[edge.to]) do
          local ride = travel.edges[link.index]
          local total = arrival + link.seconds + ride.seconds + incoming[link.index]
          if total < seconds - 8 and (edge.fare or 0) + (ride.fare or 0) <= used.money then
            seconds, best, transfer = total, edge, ride
          end
        end
      end
    end
  end
  return seconds, best, transfer
end

local function leg(a, b, travel, used)
  if not a or not b then return findLeg(a, b, travel, used) end
  local cache = stateCache(travel, travel.legs, used)
  local legs = cache[a]
  if not legs then legs = {}; cache[a] = legs end
  local result = legs[b]
  if not result then
    result = {findLeg(a, b, travel, used)}
    legs[b] = result
  end
  return result[1], result[2], result[3]
end

local hubOrder={pickup=1,objective=2,turnin=3}
local function assess(jobs, origin, travel, keep, previous, together)
  if travel.checkpoint then travel.checkpoint() end
  local stages, cursor, used = {}, {}, {money = travel.money}
  for key,value in pairs(previous or {}) do used[key] = value end
  local at, secs, reward = origin, 0, 0
  for i, job in ipairs(jobs) do cursor[i] = 1; reward = reward + job.xp end
  while true do
    local best, idx, route, transfer, elapsed, priority
    for i, job in ipairs(jobs) do
      local s = job.steps[cursor[i]]
      if s then
        local order=together and hubOrder[s.icon] or 1
        if not priority or order<=priority then
          local t, edge, nextRide = leg(at, s.loc, travel, used)
          if not elapsed or order<priority or t<elapsed then
            best,idx,route,transfer,elapsed,priority=s,i,edge,nextRide,t,order
          end
        end
      end
    end
    if not best then break end
    if elapsed == huge then return end
    if route then
      used.money = used.money - (route.fare or 0) - (transfer and transfer.fare or 0)
      if route.once then used[route.once] = true end
      table.insert(stages, { text = route.text, loc = route.from or at, boarding = route.from, icon = "goto", travel = true, key = "ride:"..route.text })
      if transfer then
        table.insert(stages, { text = transfer.text, loc = transfer.from, boarding = transfer.from, icon = "goto", travel = true })
      end
    end
    table.insert(stages, best)
    secs = secs + elapsed + best.work + 5
    at, cursor[idx] = best.loc, cursor[idx] + 1
  end
  local score = reward / math.max(1, secs)
  -- Keep close calls stable, but a long bundle should not get minutes of
  -- free travel just because its first pickup was already on the card.
  if keep and stages[1] and stages[1].key == keep then
    score = math.min(score * 1.15, reward / math.max(1, secs - SWITCH_SECONDS))
  end
  -- Use party estimates only for ranking. XP, the level threshold and personal
  -- ETA still describe the local character. Keep the same switching penalty.
  local extra,delay,credit=0,0,0
  for _,job in ipairs(jobs) do
    extra=extra+(job.partyXP or 0)
    credit=credit+(job.partyCredit or 0)
    delay=delay+(job.partyDelay or 0)
  end
  if extra>0 and reward>0 then
    -- Each job earns at most its own share of the 75% bonus, even in
    -- bundles with solo quests or a projected follow-up.
    local boost=1+credit/reward
    score=score*boost*secs/math.max(1,secs+delay)
  end
  return { steps = stages, score = score, seconds = secs, xp = reward, jobs = jobs, at = at, used = used,
    groupXP=extra>0 and reward+extra or nil, groupSeconds=extra>0 and secs+delay or nil }
end

function QT.SameRouteStop(a,b)
  if not (a and b) then return false end
  if a == b then return true end
  return a.uiMapId and a.uiMapId == b.uiMapId and a.name and a.name == b.name
    and a.x and b.x and a.y and b.y and math.abs(a.x-b.x)<0.05 and math.abs(a.y-b.y)<0.05
end

-- Keep each quest's objective order. Only eligible independent jobs can be
-- combined, and both must have work remaining before the same hand-in.
local function localWork(steps,hub,origin)
  local pickup=steps[1].icon=="pickup"
  local first=pickup and 2 or 1
  if first>=#steps then return false end
  if pickup and (not QT.SameRouteStop(steps[1].loc,hub) or QT.LegDistance(origin,steps[1].loc)>12) then return false end
  for i=first,#steps-1 do
    local step=steps[i]
    if step.icon~="objective" or QT.LegDistance(origin,step.loc)>QT.PICKUP_RANGE then return false end
  end
  return true
end

local function sharedReturn(a,b,origin,search,keep)
  local x,y=a.steps,b.steps
  local last,other=x[#x],y[#y]
  if #x<2 or #y<2 or last.icon~="turnin" or other.icon~="turnin"
      or not QT.SameRouteStop(last.loc,other.loc) then return end
  local slots=(x[1].icon=="pickup" and 1 or 0)+(y[1].icon=="pickup" and 1 or 0)
  if slots>(search.freeSlots or 1) then return end
  if not localWork(x,last.loc,origin) or not localWork(y,last.loc,origin) then return end
  return assess({a,b},origin,search,keep,nil,true)
end

-- Only offer a manual party route for trips that the ordinary search
-- could actually reach. Keep labels and estimates, never the travel graph.
local function recordPartyChoice(travel,job,trip)
  local option={id=job.id,title=job.title,level=job.level,pickup=job.steps[1].icon=="pickup",
    seconds=trip.seconds,xp=job.xp}
  if travel.partySteps then travel.partySteps[job.id]=option end
  if job.partyListed then
    travel.partyChoices=travel.partyChoices or {}
    travel.partyChoices[job.id]=option
  end
end

-- Near a ding the finish line is the missing XP. Count rewards only at the hand-in.
-- Try several first stops, plus ready-only and shared-objective alternatives. Each
-- continuation starts where the previous hand-in ended, with its remaining travel budget.
function QT.PlanToLevel(jobs, origin, travel, gap, committed, search)
  if not gap or gap <= 0 or #jobs == 0 then return end
  search = search or network(travel)
  -- Different first stops often converge. Continuations only read the trip,
  -- and assess copies the previous travel state before spending anything.
  local function single(job, at, previous)
    if not at then return assess({job}, at, search, nil, previous) end
    local cache = stateCache(search, search.trips, previous)
    local trips = cache[job]
    if not trips then trips = {}; cache[job] = trips end
    if trips[at] == nil then
      trips[at] = assess({job}, at, search, nil, previous) or false
    end
    return trips[at] or nil
  end
  local ranked, ready, total = {}, {}, 0
  local available,children,chains={},{},{}
  local function value(trip, missing) return trip.seconds / math.min(trip.xp,missing) end
  local function cheaper(a,b)
    local av,bv=value(a,gap),value(b,gap)
    return av<bv or (av==bv and a.jobs[1].id<b.jobs[1].id)
  end
  for _,job in ipairs(jobs) do
    local p=single(job,origin)
    if p and job.xp>0 then
      if job.partyListed or travel.partySteps then recordPartyChoice(travel,job,p) end
      ranked[#ranked+1]=p
      available[job.id]=true
      total=total+job.xp
      if job.steps[1].icon=="turnin" then ready[#ready+1]=p end
    end
  end
  for _,p in ipairs(ranked) do
    local parent=p.jobs[1]
    for _,child in ipairs(parent.followups or {}) do
      if not available[child.id] and not children[child.id] then
        children[child.id]={job=child,parent=parent.id}
        total=total+child.xp
        local after=single(child,p.at,p.used)
        if after and p.xp<gap then
          local steps={}
          for _,trip in ipairs({p,after}) do for _,s in ipairs(trip.steps) do steps[#steps+1]=s end end
          chains[#chains+1]={jobs={parent,child},steps=steps,xp=p.xp+child.xp,seconds=p.seconds+after.seconds,at=after.at,used=after.used}
        end
      end
    end
  end
  if total<gap then return end
  table.sort(ranked,cheaper)
  table.sort(ready,cheaper)
  local candidates,added={},{}
  local function candidate(p)
    local job=p.jobs[1]
    if not added[job.id] then candidates[#candidates+1]=job; added[job.id]=true end
  end
  for _,p in ipairs(ready) do candidate(p) end
  for i=1,math.min(12,#ranked) do candidate(ranked[i]) end
  for _,child in pairs(children) do candidates[#candidates+1]=child.job end
  local best
  local function finish(first,readyOnly)
    local taken,trips={},{}
    local xp, seconds=0,0
    -- A few yards of movement should not reverse yesterday's equally good choice.
    local switchCost=committed and first.steps[1].key~=committed and SWITCH_SECONDS or 0
    local p=first
    while p do
      if search.checkpoint then search.checkpoint() end
      seconds=seconds+p.seconds
      if best and seconds+switchCost>=best.cost then return end
      for _,job in ipairs(p.jobs) do taken[job.id]=true end
      trips[#trips+1]=p
      xp=xp+p.xp
      if xp>=gap then
        best={steps={},jobs={},seconds=seconds,cost=seconds+switchCost,xp=xp,gap=gap,origin=origin}
        for _,trip in ipairs(trips) do
          for _,s in ipairs(trip.steps) do best.steps[#best.steps+1]=s end
          for _,job in ipairs(trip.jobs) do best.jobs[#best.jobs+1]=job end
        end
        return
      end
      local nextTrip,lowest=nil,math.huge
      for _,job in ipairs(candidates) do
        if not taken[job.id] and (not children[job.id] or taken[children[job.id].parent])
            and (not readyOnly or job.steps[1].icon=="turnin") then
          local next=single(job,p.at,p.used)
          local cost=next and value(next,gap-xp)
          if cost and (cost<lowest or (cost==lowest and job.id<nextTrip.jobs[1].id)) then
            nextTrip,lowest=next,cost
          end
        end
      end
      p=nextTrip
    end
  end
  for _,p in ipairs(ready) do finish(p,true) end
  local readySeconds=best and best.seconds
  for _,chain in ipairs(chains) do finish(chain) end
  for _,p in ipairs(ranked) do if p.xp>=gap then finish(p) end end
  for i=1,math.min(6,#ranked) do finish(ranked[i]) end
  for i=1,math.min(4,#ranked) do
    for j=i+1,math.min(4,#ranked) do
      local a,b=ranked[i].jobs[1],ranked[j].jobs[1]
      if a.xp<gap and b.xp<gap and not (travel.freeSlots==1 and a.steps[1].icon=="pickup" and b.steps[1].icon=="pickup") then
        local pair=assess({a,b},origin,search)
        if pair then finish(pair) end
        local shared=sharedReturn(a,b,origin,search)
        if shared then finish(shared) end
      end
    end
  end
  if best then best.readySeconds=readySeconds end
  return best
end

function QT.PlanTrips(jobs, origin, travel, keep, search)
  search = search or network(travel)
  local ranked = {}
  for _, job in ipairs(jobs) do
    local plan = assess({job}, origin, search, keep)
    if plan then
      if job.partyListed or travel.partySteps then recordPartyChoice(travel,job,plan) end
      table.insert(ranked, plan)
    end
  end
  table.sort(ranked, function(a,b)
    if a.score ~= b.score then return a.score > b.score end
    return a.jobs[1].id < b.jobs[1].id
  end)
  local best = ranked[1]
  -- Pair nearby work even when combining two independent singles would yield the same XP.
  for i = 1, math.min(8, #ranked) do
    local parent = ranked[i].jobs[1]
    -- Chain follow-ups become available only after their parent's hand-in.
    for _, child in ipairs(parent.followups or {}) do
      local steps={}
      for _,s in ipairs(parent.steps) do table.insert(steps,s) end
      for _,s in ipairs(child.steps) do table.insert(steps,s) end
      local chain=assess({{id=parent.id,xp=parent.xp+child.xp,partyXP=parent.partyXP,
        partyCredit=parent.partyCredit,partyDelay=parent.partyDelay,steps=steps}},origin,search,keep)
      if chain and chain.score>best.score then chain.jobs={parent,child}; best=chain end
    end
    for j = i + 1, math.min(8, #ranked) do
      local plan = assess({ranked[i].jobs[1], ranked[j].jobs[1]}, origin, search, keep)
      if plan and plan.score > best.score and not (travel.freeSlots == 1 and
          ranked[i].jobs[1].steps[1].icon=="pickup" and ranked[j].jobs[1].steps[1].icon=="pickup") then best = plan end
    end
  end
  if best then
    best.origin, best.keep, best.singles = origin, keep, {}
    -- Compare a pickup against closer accepted quests using actual trip time,
    -- without the bonus for staying on the previous step.
    local first = best.steps[1]
    local distance = first.icon == "pickup" and QT.LegDistance(origin, first.loc)
    -- Keep the scores for /qt debug, never the search or its cached routes.
    for rank, trip in ipairs(ranked) do
      local job = trip.jobs[1]
      if distance and distance < huge and job.steps[1].icon ~= "pickup" and job.title then
        local yards = QT.LegDistance(origin, job.steps[1].loc)
        local rate = trip.xp / trip.seconds
        if yards < distance and yards <= QT.PICKUP_RANGE and (not best.nearby or rate > best.nearby.rate) then
          best.nearby = {title=job.title, rate=rate}
        end
      end
      if job.steps[1].icon ~= "pickup" or rank <= 8 then
        best.singles[job.id] = {rank=rank, seconds=trip.seconds, xp=trip.xp, score=trip.score}
      end
    end
  end
  return best
end

-- Extend the forecast from each hand-in. Only the first two independent
-- trips can become one scored trip, and only if that saves time.
function QT.ExtendRoute(plan, jobs, travel, gap, search)
  if not plan.at or plan.xp>=gap then return end
  search = search or network(travel)
  local taken, pool = {}, {}
  local function take(job)
    taken[job.id] = true
    for _, child in ipairs(job.followups or {}) do pool[#pool+1] = child end
  end
  for _, job in ipairs(jobs) do pool[#pool+1] = job end
  for _, job in ipairs(plan.jobs) do take(job) end
  local more = {steps={}, jobs={}, seconds=0, xp=0, gap=gap}
  local at, used, xp = plan.at, plan.used, plan.xp
  -- Cap the greedy search at 12 trips to bound the work per refresh.
  for round = 1, 12 do
    if xp >= gap then break end
    local best,independent
    for index, job in ipairs(pool) do
      if not taken[job.id] then
        local trip = assess({job}, at, search, nil, used)
        if trip and (not best or trip.score > best.score or (trip.score == best.score and job.id < best.jobs[1].id)) then
          best,independent = trip,index<=#jobs
        end
      end
    end
    if not best then break end
    local joined=round==1 and independent and #plan.jobs==1
      and sharedReturn(plan.jobs[1],best.jobs[1],plan.origin,search,plan.keep)
    if joined and joined.seconds<plan.seconds+best.seconds then
      for k,v in pairs(joined) do plan[k]=v end
      plan.nearby=nil
      plan.more=more -- retain the forecast threshold even if this pair reaches it
      take(best.jobs[1])
      at,used,xp=plan.at,plan.used,plan.xp
    else
      for _, s in ipairs(best.steps) do more.steps[#more.steps+1] = s end
      for _, job in ipairs(best.jobs) do more.jobs[#more.jobs+1] = job; take(job) end
      more.seconds, more.xp, xp = more.seconds + best.seconds, more.xp + best.xp, xp + best.xp
      at, used = best.at, best.used
    end
  end
  if more.steps[1] then plan.more = more end
end

local locCache = {}
local function location(p)
  local loc = locCache[p]
  if not loc then loc = QT.MapLocation(p[1], p[2]/100, p[3]/100, p[4]); locCache[p] = loc end
  return loc
end

local function stopLabel(loc)
  if not loc then return end
  local parts = {}
  if loc.name and loc.name ~= loc.zone then parts[#parts+1] = loc.name end
  if loc.zone then parts[#parts+1] = loc.zone end
  if loc.x and loc.y then parts[#parts+1] = ("%.1f, %.1f"):format(loc.x,loc.y) end
  if #parts > 0 then return table.concat(parts," · ") end
end

local DIM = "|cffaaaaaa"

local function handinReward(xp,remaining,target)
  local text=L["+%s XP"]:format(QT.Commas(xp))
  if remaining and remaining>0 then
    remaining=remaining-xp
    text=text.." · "..(remaining>0 and L["%s XP left"]:format(QT.Commas(remaining)) or L["Level %d"]:format(target))
  end
  return text,remaining
end

function QT.RouteRows(plan,level)
  local more = plan.more or {steps={},jobs={},seconds=0,xp=0}
  local xp, gap = plan.xp+more.xp, plan.gap or more.gap
  local minutes = math.ceil((plan.seconds+more.seconds)/60)
  local target = plan.targetLevel or (level or UnitLevel("player"))+1
  local title, note
  if gap and xp>=gap then
    title = L["Level %d in ~%d min"]:format(target,minutes)
    note = L["%s XP needed · %s XP on this trip"]:format(QT.Commas(gap),QT.Commas(xp))
  else
    title = L["~%d min · %s quest XP"]:format(minutes,QT.Commas(xp))
    local short = gap and gap-xp or plan.shortfall
    if short then note = L["After this trip: %s XP to level %d"]:format(QT.Commas(short),target) end
  end
  local jobs, steps = {}, {}
  for _,list in ipairs({plan.jobs,more.jobs}) do for _,job in ipairs(list) do jobs[job.id] = job end end
  for _,list in ipairs({plan.steps,more.steps}) do for _,s in ipairs(list) do steps[#steps+1] = s end end
  -- One row per stop: what to do there, XP on the right; the full label and every step go in the tooltip.
  local stops, cur, lastStop, remaining = {}, nil, nil, gap
  for _,s in ipairs(steps) do
    local job = jobs[s.questID]
    local interaction = s.icon=="pickup" or s.icon=="turnin" or s.icon=="objective"
    local place = interaction and stopLabel(s.loc)
    local text = s.text
    if place and s.icon=="pickup" and job and job.title and s.loc.name then
      text = L["Pick up %s"]:format(job.title)
    end
    if s.bagReady then text = text.." · "..L["quest item in bags"] end
    local action = text
    if s.icon=="turnin" and job then
      local reward
      reward,remaining=handinReward(job.xp,remaining,target)
      text=text.." · "..reward
    end
    if not place or not QT.SameRouteStop(lastStop,s.loc) then
      local n = #stops+1
      local boarding = s.travel and stopLabel(s.boarding)
      local label = n..". "..(place or text)..(boarding and (" · "..boarding) or "")
      -- Travel is the connective tissue between stops: dimmed, details in the tooltip.
      cur = {style="routeStop", label=label, text=DIM..text.."|r",
        loc=place and s.loc or s.boarding, steps={}, checks={}, xp=0, key=s.key or label}
      cur.kind = cur.loc and "goto" or nil
      stops[n] = cur
    end
    if place then cur.steps[#cur.steps+1] = text end
    if s.reason then cur.steps[#cur.steps+1] = s.reason end
    if s.icon=="turnin" and job then cur.xp = cur.xp+job.xp end
    if interaction and s.questID then cur.checks[#cur.checks+1] = {icon=s.icon, questID=s.questID} end
    -- The row says the stop's main action (a hand-in beats a pickup beats an objective); a camp names
    -- the quest and, dimmed, what to find there.
    if interaction and (not cur.icon or (s.icon=="turnin" and cur.icon~="turnin")) then
      local camp = s.icon=="objective" and s.loc.name ~= s.loc.zone and s.loc.name
      cur.icon = s.icon
      cur.text = camp and ((job and job.title or action)..DIM.." · "..camp.."|r") or action
    end
    lastStop = place and s.loc or nil
  end
  if stops[1] then stops[#stops].last = true end
  for _,stop in ipairs(stops) do
    stop.tip = {stop.label}
    for _,line in ipairs(stop.steps) do stop.tip[#stop.tip+1] = line end
    if stop.xp > 0 then stop.right = L["+%s XP"]:format(QT.Commas(stop.xp)) end
  end
  return stops, title, note, minutes
end

function QT.RouteOverview(plan)
  if not plan then return L["No route is available from your current position."] end
  local stops, title, note = QT.RouteRows(plan)
  local lines={title, note}
  for _,stop in ipairs(stops) do
    lines[#lines+1]=""
    lines[#lines+1]=stop.label
    for _,line in ipairs(stop.steps) do lines[#lines+1]="    "..line end
  end
  return table.concat(lines,"\n")
end

local function matchesCharacter(q,race,faction)
  return q.faction:find(faction,1,true) and (q.races==0 or (race and floor(q.races / 2^(race-1)) % 2 == 1))
end

function QT.RouteBands()
  local lines = {L["Catalog zones for your character"]}
  local faction = UnitFactionGroup("player")=="Horde" and "H" or "A"
  local _,_,race = UnitRace("player")
  local zones = {}
  for _, q in pairs(QT.RouteQuests) do
    if matchesCharacter(q,race,faction) then
      local lo = QT.LevelBand(q.level)
      zones[lo] = zones[lo] or {}
      zones[lo][q.giver[1]] = true
    end
  end
  for i, maps in ipairs(QT.RouteRegions) do
    local lo,hi=QT.LevelBand(i==1 and 1 or i*5+1)
    local names={}
    for _,map in ipairs(maps) do
      local info=zones[lo] and zones[lo][map] and C_Map.GetMapInfo(map)
      if info then table.insert(names,info.name) end
    end
    if #names>0 then table.insert(lines,lo.."–"..hi.."  "..table.concat(names,", ")) end
  end
  return table.concat(lines,"\n")
end

function QT.RouteEligible(q, level, race, faction, done)
  if q.min > level or q.level > level + 2 or q.level < level - 5 then return false end
  if not matchesCharacter(q,race,faction) then return false end
  if q.closedBy and done(q.closedBy) then return false end
  for _, id in ipairs(q.all or {}) do if not done(id) then return false end end
  if q.any then
    for _, id in ipairs(q.any) do if done(id) then return true end end
    return false
  end
  return true
end

local function objectiveStep(q,work)
  -- Area membership alone says nothing about distance to the next spawn.
  local step={icon="objective",questID=q.questID,key="do:"..q.questID,loc=q.loc,work=work,
    text=L["Go do %s"]:format(q.title)}
  if q.inArea then
    step.areaTitle=q.title
    local objectives=q.objectives
    if objectives and #objectives==1 and (objectives[1].need or 0)>0 then
      local o=objectives[1]
      step.count=(o.have or 0).."/"..o.need
      step.detail=o.text
    end
  end
  return step
end

local function makeJob(id, q, held, complete)
  local steps = {}
  local title = held and held.title or q.title
  local function step(icon, loc, label, work, key)
    if not loc then return false end
    table.insert(steps, { icon = icon, loc = loc, text = label, work = work, questID = id, key = key..id })
    return true
  end
  if not held and not step("pickup", location(q.giver), L["Pick up %s from %s"]:format(title, q.giver[4]), 5, "pickq:") then return end
  local carrying=q.items and C_Item and C_Item.GetItemCount
  for _,item in ipairs(q.items or {}) do
    if not carrying or C_Item.GetItemCount(item[1])<item[2] then carrying=false; break end
  end
  if carrying and not held then steps[1].bagReady=true end
  if not complete and not carrying then
    local progress = held and QT.Progress(held) or 0
    local groupSpeed=1 + 0.25 * (held and held.shared or 0)
    local work = 75 * (1 - progress) / groupSpeed
    if held and held.loc and held.loc.wx and (#q.camps > 0 or #(held.objectives or {}) > 0) then
      local credits=0
      for _,obj in ipairs(held.objectives or {}) do credits=credits+math.max(0,(obj.need or 0)-(obj.have or 0)) end
      local estimate=math.max(work * math.max(1,#q.camps),credits * 20 / groupSpeed)
      steps[#steps+1]=objectiveStep(held,held.secondsLeft or estimate)
    else
      for _, camp in ipairs(q.camps) do
        if not step("objective", location(camp), L["%s · %s"]:format(title, camp[4]), work, "do:") then return end
      end
    end
  end
  local finish = complete and held.loc and held.loc.wx and held.loc or location(q.finish)
  if not step("turnin", finish, L["Hand in %s"]:format(title), 6, "end:") then return end
  local xp=held and held.xp or q.xp
  if xp<=0 then return end
  return { id = id, title = title, level = q.level, steps = steps, xp = xp }
end

function QT.PreviewBand(level)
  local origin = QT.PlayerLocation()
  if not origin then return L["No route is available from your current position."] end
  local lo,hi = QT.LevelBand(level)
  local lines={L["Levels %d–%d · preview from your position"]:format(lo,hi)}
  local _,_,race=UnitRace("player")
  local side=UnitFactionGroup("player")=="Horde" and "H" or "A"
  local simulated={}
  local function done(id) return simulated[id] or C_QuestLog.IsQuestFlaggedCompleted(id) end
  local travel=QT.ReadTravel(origin)
  for trip=1,3 do
    local jobs={}
    for id,q in pairs(QT.RouteQuests) do
      if q.level>=lo and q.level<=hi and not done(id) and not QuestTriageCharDB.hidden[id]
          and QT.RouteEligible(q,level,race,side,done) then
        local job=makeJob(id,q,nil,false)
        if job then table.insert(jobs,job) end
      end
    end
    local plan=QT.PlanTrips(jobs,origin,travel)
    if not plan then break end
    table.insert(lines,"")
    for _,s in ipairs(plan.steps) do
      table.insert(lines,s.text.." · "..(s.loc.zone or "?"))
    end
    for _,job in ipairs(plan.jobs) do simulated[job.id]=true end
    origin=plan.steps[#plan.steps].loc
    -- Future cooldowns are unknown. Preview reusable scheduled travel on subsequent trips.
    for i=#travel.edges,1,-1 do if travel.edges[i].once then table.remove(travel.edges,i) end end
  end
  if #lines==1 then table.insert(lines,L["No eligible catalog trip at this level."]) end
  return table.concat(lines,"\n")
end

-- Both the overview and the planner walk the same bounded prerequisite
-- graph. Only a job already eligible for this character can be selected.
local function nextPrerequisite(target,available,level,race,faction,done,cost,preferred)
  if not target or not QT.RouteQuests[target] then return end
  local visited,db={},QuestTriageCharDB
  local best,lowest
  local remaining=48
  local function visit(id,depth)
    if remaining<=0 or depth>12 or visited[id] or db.hidden[id] or db.deferred[id] or done(id) then return end
    remaining=remaining-1
    visited[id]=true
    local job=available[id]
    if job then
      local value=cost(job)
      if value and value<huge and (not best or id==preferred or
          (best.id~=preferred and (value<lowest or value==lowest and id<best.id))) then
        best,lowest=job,value
      end
      return
    end
    local q=QT.RouteQuests[id]
    if not q or not q.level or not q.min or not q.faction or not q.races or not matchesCharacter(q,race,faction)
        or q.min>level or q.level>level+2 or q.level<level-5 or (q.closedBy and done(q.closedBy)) then return end
    for _,req in ipairs(q.all or {}) do visit(req,depth+1) end
    if q.any then
      for _,req in ipairs(q.any) do if done(req) then return end end
      for _,req in ipairs(q.any) do visit(req,depth+1) end
    end
  end
  visit(target,0)
  return best
end

function QT.CatchUpJob(target,jobs,origin,level,race,faction,done,search,preferred)
  if not target or not QT.RouteQuests[target] then return end
  local available={}
  for _,job in ipairs(jobs) do available[job.id]=job end
  return nextPrerequisite(target,available,level,race,faction,done,function(job)
    if not search then return QT.LegDistance(origin,job.steps[1].loc) end
    local trip=assess({job},origin,search)
    return trip and trip.seconds
  end,preferred)
end

local function chainChoice(id,step)
  return {id=id,title=QT.RouteQuests[id].title,pickup=true,step=step}
end

-- Browsing the four visible quests reuses completed route estimates.
-- It never launches another search or saves the travel graph.
function QT.PartyPrerequisite(id)
  local steps=QT.partySteps
  local api=C_QuestLog
  if not steps or steps[id] or not QT.RouteQuests[id] or not api.IsQuestFlaggedCompleted or InCombatLockdown() then return end
  local held=api.GetLogIndexForQuestID and api.GetLogIndexForQuestID(id)
  if issecretvalue(held) or held then return end
  local unknown=false
  local function done(req)
    local flag=api.IsQuestFlaggedCompleted(req)
    if issecretvalue(flag) then unknown=true; return true end
    return flag
  end
  local step=nextPrerequisite(id,steps,steps.level,steps.race,steps.faction,done,
    function(item) return item.seconds end)
  if step and not unknown then return chainChoice(id,step) end
end

local function hasMissingChain(peers,held)
  for _,m in ipairs(peers) do
    if m.log then
      for id in pairs(m.log) do
        local q=QT.RouteQuests[id]
        if q and not held[id] and ((q.all and q.all[1]) or (q.any and q.any[1])) then return true end
      end
    end
  end
end

local function continueChain(choice,peers,held,jobs,origin,travel,done)
  local steps,prior=travel.partySteps,choice.step
  if not steps or not prior or held[choice.id] then return end
  if not prior.pickup and not held[prior.id] and not done(prior.id) then return end
  local shared=false
  for _,m in ipairs(peers) do if m.log and m.log[choice.id] then shared=true; break end end
  if not shared then return end
  local search=network(travel)
  local job=QT.CatchUpJob(choice.id,jobs,origin,steps.level,steps.race,steps.faction,done,search,prior.id)
  if not job or job.id==choice.id then return nil,search end
  local route=QT.PlanTrips({job},origin,travel,QuestTriageCharDB.committed,search)
  if route then
    travel.partyChoices=travel.partyChoices or {}
    travel.partyChoices[choice.id]=chainChoice(choice.id,steps[job.id])
    route.partyPriority=choice.id
  end
  return route,search
end

function QT.PartyRankingBonus(fit,nearby)
  return nearby>0 and 0.75*fit/nearby or 0
end

-- One estimate per candidate, outside the repeated trip search. Nearby peers
-- share the travel leg. Use local reward as a proxy, since XP varies by level.
local function groupWork(job,held,peers,playerLevel)
  local count,slowest,nearby,fit=0,0,0,0
  local level=held and held.level or job.level
  local objectives=held and held.objectives
  local own,maximum
  for _,m in ipairs(peers) do
    if m.log and m.log[job.id] then job.partyListed=true end
    local p=m.active and m.near and QT.PeerProgress(m,job.id)
    -- A route-only report can confirm a match, never a missing quest.
    if p or (m.near and m.log) then nearby=nearby+1 end
    if p then
      count=count+1
      if m.level and m.level~=playerLevel then job.mixedLevels=true end
      if not QT.PartyAboveRange(m.level,level,p) then fit=fit+1 end
      if held and p.need and p.need>0 and not p.ready then
        slowest=math.max(slowest,p.left/p.need)
        if not own then
          own=QT.PartyProgress(held)
          if own.remaining and own.need>0 and QT.SameObjectives(objectives,own) then
            maximum=own.remaining -- private to this candidate
          end
        end
        -- Count shared kills once, but different targets separately.
        if maximum and p.remaining and QT.SameObjectives(objectives,p) then
          for i,left in ipairs(p.remaining) do maximum[i]=math.max(maximum[i],left) end
        end
      end
    end
  end
  if count==0 then return end
  job.partyXP=job.xp*count
  job.partyCredit=job.xp*QT.PartyRankingBonus(fit,nearby)
  job.partyFit,job.partyNearby=fit,nearby
  if not own then return end
  if maximum then
    local total=0
    for _,left in ipairs(maximum) do total=total+left end
    slowest=math.max(slowest,total/own.need)
  end
  local work=0
  for _,s in ipairs(job.steps) do
    if s.icon=="objective" then work=work+s.work end
  end
  local fraction=own.need>0 and own.left/own.need or 0
  -- When the player is already done, use the catalog's default camp time.
  local full=fraction>0 and work>0 and work/fraction or 75
  job.partyDelay=math.max(0,slowest*full-work)
end

-- Compare currently eligible offers and accepted quests using the character's observed state.
function QT.BuildPowerPlan(player, buckets, offers, origin, travel, goalOnly)
  if not origin or player.level >= 60 then return end
  travel.partyChoices,travel.partySteps,travel.catchUp=nil,nil,nil
  local db = QuestTriageCharDB
  local _, _, race = UnitRace("player")
  local faction = UnitFactionGroup("player") == "Horde" and "H" or "A"
  if not race then return end
  local held, eligible, completed, jobs = {}, {}, {}, {}
  local questie = QT.GuideReady()
  local _, logCount = C_QuestLog.GetNumQuestLogEntries()
  travel.freeSlots = logCount and C_QuestLog.GetMaxNumQuestsCanAccept() - logCount
  local full = travel.freeSlots and travel.freeSlots <= 0
  -- With live availability (or no free slots), only the offers and the log
  -- can contribute catalog jobs. Keep the full fallback for standalone use.
  local limited=questie or full
  local candidates=limited and {} or QT.RouteQuests
  if questie and not full then
    for _,p in ipairs(offers or {}) do
      if not p.event and not p.isGroup then candidates[p.questID]=QT.RouteQuests[p.questID] end
    end
  end
  for bucket, list in pairs(buckets) do
    for _, e in ipairs(list) do
      local id = e.quest.questID
      if id then
        held[id],eligible[id]=e.quest,bucket
        if limited then candidates[id]=QT.RouteQuests[id] end
      end
    end
  end
  local function done(id)
    if completed[id] == nil then completed[id] = C_QuestLog.IsQuestFlaggedCompleted(id) or false end
    return completed[id]
  end
  local scanned = 0
  for id, q in pairs(candidates) do
    scanned = scanned + 1
    if travel.checkpoint and scanned % 64 == 0 then travel.checkpoint() end
    local h, bucket = held[id], eligible[id]
    local ok = bucket == "turnin" or bucket == "now" and not h.slow and not (h.blockers and h.blockers[1])
    if not h and not full and not db.hidden[id] and not db.deferred[id] and not db.notOffered[id]
        and QT.RouteEligible(q, player.level, race, faction, done)
        and not done(id) and not C_QuestLog.GetLogIndexForQuestID(id) then
      local tag = C_QuestLog.GetQuestTagInfo(id)
      ok = not tag or (not tag.isElite and not ({[1]=true,[41]=true,[62]=true,[81]=true,[85]=true,[88]=true,[89]=true})[tag.tagID])
    end
    if ok then
      local job = makeJob(id, q, h, bucket == "turnin")
      if job then table.insert(jobs, job) end
    end
  end
  -- Live offers extend the bundled bands when Questie can identify every stop.
  if questie and not full then
    for _, p in ipairs(offers or {}) do
      if not p.event and not p.isGroup and not QT.RouteQuests[p.questID] and not held[p.questID] and not db.hidden[p.questID]
          and not db.deferred[p.questID] and p.giver and p.giver.yards and p.giver.yards<2500
          and p.level and p.level>=player.level-4 and p.level<=player.level+2 then
        QT.PickupItinerary(p)
        if p.camps and p.finish and p.xp and p.xp>0 then
          local steps={{icon="pickup",loc=p.giver,questID=p.questID,key="pickq:"..p.questID,work=5,
            text=L["Pick up %s from %s"]:format(p.title,p.giver.name or p.title)}}
          for _,loc in ipairs(p.camps) do table.insert(steps,{icon="objective",loc=loc,questID=p.questID,
            key="do:"..p.questID,work=75,text=L["Go do %s"]:format(p.title)}) end
          table.insert(steps,{icon="turnin",loc=p.finish,questID=p.questID,key="end:"..p.questID,
            work=6,text=L["Hand in %s"]:format(p.title)})
          table.insert(jobs,{id=p.questID,title=p.title,level=p.level,steps=steps,xp=p.xp})
        end
      end
    end
  end
  -- Completed quests outside the catalog can still be the most profitable stop.
  for _, e in ipairs(buckets.turnin) do
    local q = e.quest
    if q.questID and not QT.RouteQuests[q.questID] and q.loc and q.loc.wx and (q.xp or 0)>0 then
      table.insert(jobs,{id=q.questID,title=q.title,xp=q.xp,steps={{icon="turnin",questID=q.questID,key="end:"..q.questID,
        text=L["Hand in %s"]:format(q.title),loc=q.loc,work=6}}})
    end
  end
  if questie then
    for _,e in ipairs(buckets.now) do
      local q=e.quest
      -- q.helpers: the marker shows one of several stops, so the trip can't be priced.
      if q.questID and not QT.RouteQuests[q.questID] and not q.slow and not q.helpers and not (q.blockers and q.blockers[1])
          and q.loc and q.loc.wx and (q.xp or 0)>0 then
        local finish=QT.QuestFinisher(q.questID)
        if finish then
          local remaining=math.max(1,75*(1-QT.Progress(q)))
          table.insert(jobs,{id=q.questID,title=q.title,xp=q.xp,steps={
            objectiveStep(q,q.secondsLeft or remaining),
            {icon="turnin",questID=q.questID,key="end:"..q.questID,text=L["Hand in %s"]:format(q.title),loc=finish,work=6}}})
        end
      end
    end
  end
  for _, job in ipairs(jobs) do
    local parent=QT.RouteQuests[job.id]
    local childId=parent and parent.closedBy
    local child=childId and QT.RouteQuests[childId]
    if child and not held[childId] and not done(childId) and not db.hidden[childId] and not db.deferred[childId]
        and QT.RouteEligible(child,player.level,race,faction,function(id) return id==job.id or done(id) end) then
      -- Only project an explicit prerequisite relationship in both records.
      for _, reqs in ipairs({child.any or {},child.all or {}}) do
        for _, required in ipairs(reqs) do
          if required==job.id then job.followups={makeJob(childId,child,nil,false)} end
        end
      end
    end
  end
  local mode=QT.PartyMode()
  local search
  if not goalOnly and mode=="together" and db.sharePlan then
    local peers=QT.PartyMembers()
    if peers then
      local choice=QT.partyPriority
      if hasMissingChain(peers,held) then travel.partySteps={level=player.level,race=race,faction=faction} end
      for _,job in ipairs(jobs) do
        groupWork(job,held[job.id],peers,player.level)
        if db.hidden[job.id] or db.deferred[job.id] then job.partyListed=nil end
        -- Revalidate on each refresh. A quest removed from our log must
        -- never turn into an instruction to pick it up again.
        if choice and choice.id==job.id and job.partyListed
            and (held[job.id] or (choice.pickup and not QT.PartyPickupBlocker(job.id))) then
          local route=QT.PlanTrips({job},origin,travel,db.committed)
          if route then route.partyPriority=job.id; return route end
        end
      end
      if choice and choice.step then
        local route
        route,search=continueChain(choice,peers,held,jobs,origin,travel,done)
        if route then return route end
      end
    end
  end
  local focus = not goalOnly and mode~="independent" and db.sharePlan and QT.PartyFocus()
  if focus then
    local direct
    for _,job in ipairs(jobs) do if job.id==focus then direct=job; break end end
    if direct and mode=="leader" then return QT.PlanTrips({direct},origin,travel,db.committed) end
    if not held[focus] then
      if not direct and QT.RouteQuests[focus] then search=search or network(travel) end
      local nextJob=direct or QT.CatchUpJob(focus,jobs,origin,player.level,race,faction,done,search)
      if nextJob then
        travel.catchUp={target=focus,id=nextJob.id,title=nextJob.title}
        if QT.catchTarget==focus then
          local route=QT.PlanTrips({nextJob},origin,travel,db.committed,search)
          if route then route.catchingUp=true; return route end
        end
      end
    end
  end
  local gap=(player.xpMax or 0)-(player.xp or 0)
  local tryGoal=gap>0 and (goalOnly or gap<=player.xpMax*0.25 or select(2,QT.QuestForecast(buckets,player)))
  if #jobs==0 or (goalOnly and not tryGoal) then return end
  -- One graph per refresh, shared by all searches. Leg caches distinguish
  -- remaining fares and spent cooldowns, and never enter the returned plan.
  search=search or network(travel)
  if tryGoal then
    if travel.checkpoint then travel.checkpoint("goal") end
    local goal=QT.PlanToLevel(jobs,origin,travel,gap,db.committed,search)
    if travel.checkpoint then travel.checkpoint("done") end
    if goal then goal.targetLevel=player.level+1; return goal end
  end
  local plan=QT.PlanTrips(jobs,origin,travel,db.committed,search)
  if plan and gap>0 then
    QT.ExtendRoute(plan,jobs,travel,gap,search)
    if tryGoal then plan.shortfall=math.max(0,gap-plan.xp) end
  end
  return plan
end

-- Only the scored trip belongs on the card. plan.more is a longer forecast.
local function pickupSummary(plan, loc, tip, player)
  local lines = {}
  if loc and loc.zone and loc.zone~=player.zone then lines[1]=loc.zone end
  local count = #plan.jobs
  local quests = count == 1 and L["1 quest"] or L["%d quests"]:format(count)
  lines[#lines+1] = L["%s · %s XP · ~%d min"]:format(quests, QT.Commas(plan.xp), math.ceil(plan.seconds / 60))
  for _, job in ipairs(plan.jobs) do
    if job.id ~= plan.steps[1].questID and job.title then
      tip[#tip+1] = L["Also on this trip: %s"]:format(job.title)
    end
  end
  local other = plan.nearby
  local rate = plan.xp / plan.seconds
  if other and other.rate > 0 and rate >= 1.1 * other.rate then
    local ratio = ("%.1f"):format(rate / other.rate):gsub("%.0$", "")
    lines[#lines+1] = L["~%s× XP/min vs %s"]:format(ratio, other.title)
    tip[#tip+1] = L["This trip: %.1f XP/min · %s alone: %.1f XP/min"]:format(rate*60, other.title, other.rate*60)
  end
  return table.concat(lines, "\n")
end

function QT.PowerAction(plan, player)
  local first = plan.steps[1]
  local lo, hi = QT.LevelBand(player.level)
  local tip = { L["Levels %d–%d · estimated trip: %d min"]:format(lo, hi, math.ceil(plan.seconds / 60)) }
  if plan.groupXP then
    local mixed
    for _,job in ipairs(plan.jobs) do
      if job.mixedLevels then mixed=true; break end
    end
    local minutes=math.ceil(plan.groupSeconds/60)
    if mixed then
      tip[#tip+1]=L["Mixed levels · ~%d min together · %s XP for you"]:format(minutes,QT.Commas(plan.xp))
    else
      tip[#tip+1]=L["Nearby group estimate · %s XP in ~%d min"]:format(QT.Commas(plan.groupXP),minutes)
    end
    for _,job in ipairs(plan.jobs) do
      if job.partyFit and (mixed or job.partyFit<job.partyNearby) then
        tip[#tip+1]=L["%s · %d/%d nearby teammates count toward priority"]:format(job.title,job.partyFit,job.partyNearby)
      end
    end
    local extra=floor(plan.groupSeconds-plan.seconds+0.5)
    if extra>0 then
      table.insert(tip,L["Includes ~%d sec for teammates' remaining work."]:format(extra))
    end
    if not mixed then table.insert(tip,L["Group XP assumes everyone earns your reward."]) end
  end
  if plan.gap then
    table.insert(tip,L["%s XP needed · %s XP on this trip"]:format(QT.Commas(plan.gap),QT.Commas(plan.xp)))
    if plan.readySeconds and math.ceil(plan.readySeconds/60)>math.ceil(plan.seconds/60) then
      table.insert(tip,L["Ready hand-ins alone: ~%d min"]:format(math.ceil(plan.readySeconds/60)))
    end
  end
  if first.partyNeeds then
    for i=2,#first.partyNeeds do tip[#tip+1]=first.partyNeeds[i] end
  end
  for i=1,math.min(3,#plan.steps) do table.insert(tip, i..". "..plan.steps[i].text) end
  if first.loc then
    local destination=stopLabel(first.boarding or (not first.travel and first.loc))
    if destination then table.insert(tip,destination) end
  end
  local loc = first.loc and setmetatable({}, {__index=first.loc})
  local yards = QT.LegDistance(plan.origin, loc)
  if loc and yards < huge then loc.yards = yards end
  local reason=first.reason
  if plan.gap and not reason then
    reason=L["Level %d in ~%d min · %s XP"]:format(player.level+1,math.ceil(plan.seconds/60),QT.Commas(plan.xp))
  elseif plan.shortfall and not reason then
    reason=L["%s XP here · %s XP still needed"]:format(QT.Commas(plan.xp),QT.Commas(plan.shortfall))
  end
  local stepDetail, tripSummary
  if first.icon=="turnin" then
    for _,job in ipairs(plan.jobs) do
      if job.id==first.questID then
        stepDetail=handinReward(job.xp,plan.gap or (plan.shortfall and plan.shortfall+plan.xp),plan.targetLevel or player.level+1)
        break
      end
    end
  elseif first.areaTitle and loc and loc.yards and not reason then
    local target=loc.name and loc.name~=first.areaTitle and loc.name or L["Objective"]
    if first.detail and first.detail~="" then tip[#tip+1]=first.detail end
    tripSummary=first.count and target.." · "..first.count or target
  elseif first.bagReady then
    stepDetail=L["quest item in bags"]
  elseif first.icon=="pickup" and plan.singles and not reason then
    tripSummary=pickupSummary(plan,loc,tip,player)
  elseif first.travel and not first.reason and plan.steps[2] and plan.steps[2].loc and plan.steps[2].loc.name then
    stepDetail=L["Next: %s"]:format(plan.steps[2].loc.name)
  end
  return { text=first.areaTitle or first.text, planned=true, showRange=not first.travel and yards<huge, stepDetail=stepDetail, tripSummary=tripSummary, icon=first.icon=="flight" and "flight" or first.travel and "hearth" or first.icon, sub=reason or (plan.steps[2] and plan.steps[2].text) or tip[1],
    loc=loc, kind=loc and "goto" or "quest", data=first.questID, key=first.key, skips=first.icon=="pickup" and {{questID=first.questID,title=QT.RouteQuests[first.questID] and QT.RouteQuests[first.questID].title or first.text}} or nil,
    questID=first.questID, tip=tip }
end

-- Stops of the last route that game data now shows as done (picked up, objectives complete, handed in) are
-- added to done = { {key, text}, ... } once each, so the timeline can check them off. Never on a guess:
-- a camp stop only counts once its whole quest is complete.
function QT.RecordRouteDone(prev, quests, done)
  if not prev then return end
  local log, have = {}, {}
  for _, q in ipairs(quests or {}) do log[q.questID] = q end
  for _, s in ipairs(done) do have[s.key] = true end
  local function finished(c)
    if C_QuestLog.IsQuestFlaggedCompleted(c.questID) then return true end
    local q = log[c.questID]
    return q ~= nil and (c.icon == "pickup" or (c.icon == "objective" and q.isComplete == true))
  end
  for _, stop in ipairs((QT.RouteRows(prev))) do
    local ok = stop.checks[1] ~= nil and not have[stop.key]
    for _, c in ipairs(stop.checks) do ok = ok and finished(c) end
    if ok then
      done[#done+1] = { key = stop.key, text = (stop.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) }
      have[stop.key] = true
    end
  end
end

-- The panel shows the route a few stops at a time (size). Unscrolled (offset nil) the window starts at the
-- last stop done: done, now, next. Returns the first and last step shown and the largest offset.
function QT.RouteWindow(total, done, size, offset)
  local max = math.max(0, total - size)
  local first = math.max(0, math.min(max, offset or done - 1))
  return first + 1, math.min(total, first + size), max
end
