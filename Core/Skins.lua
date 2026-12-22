-- Forever Hunter Pets · Erhebung der Skin-Nummern (#289, Epic #185 Trophäenwand). Entwicklerbefehl /fhp skins, nicht
-- in der Hilfe (wie /fhp api): Der Maintainer lässt ihn vor einem Release laufen, die Nummern kommen über den Import
-- (tools/import-observations.mjs → tools/eigene/aussehen.json) in die Stammdaten (disp). Spieler lesen die Tiere der
-- Daten nicht mit (Entscheidung des Maintainers, 19.12.2026); seit #294 liest jedes Addon aber die Nummern der Tiere,
-- die auf der Wand noch keine haben, solange der Reiter „Trophäen“ offen ist (unten, „Lesen im Betrieb“).
-- Weg laut Probe (docs/technik/api-befunde.md): ein frischer PlayerModel-Rahmen, SetCreature(NPC-ID), dann nennt
-- GetDisplayInfo() die Skin-Nummer (displayID), sobald der Client das Tier kennt – auch eines, das nicht in der Nähe
-- ist; er holt es nach ein paar Sekunden nach. Ein schon benutzter Rahmen behielte Modell und Nummer des vorigen
-- Tiers (#131), deshalb je Tier ein eigener Rahmen, unsichtbar (Alpha 0). 0 heißt „nicht geladen“.
-- Ergebnis: ForeverHunterPetsDB.skins[NPC-ID] = Nummer. Abgefragt werden alle Tiere der Daten ohne Eintrag dort, je
-- BATCH zugleich; jedes wartet auf OnModelLoaded oder höchstens WAIT Sekunden, nach TRIES Versuchen ohne Nummer geht es
-- weiter. In Kampf oder Instanz (ns.Quiet) ruht die Erhebung. Die Rahmen bleiben bis zum /reload (WoW gibt Rahmen nicht
-- frei), versteckt kosten sie nichts; für einen einmaligen Lauf ist das in Ordnung.
local _, ns = ...
local D = ns.Data

local BATCH, WAIT, TRIES, REPORT_EVERY, QUIET_WAIT, NEXT_WAIT = 10, 5, 3, 50, 5, 0.2
local job   -- die laufende Erhebung oder nil

local function store()
  if type(ns.db.skins) ~= "table" then ns.db.skins = {} end
  return ns.db.skins
end

-- Skin-Nummer aus dem Rahmen, nil solange nichts geladen ist
local function readSkin(frame)
  if not (frame and frame.GetDisplayInfo) then return nil end
  local ok, d = pcall(frame.GetDisplayInfo, frame)
  d = ok and ns.clean(d) or nil
  if type(d) == "number" and d > 0 and d == math.floor(d) then return d end
  return nil
end

local function say(msg) ns.Print("Skins: " .. msg) end

local function summary(j, word)
  return ("%s – %d erhoben, %d nicht geladen, %d schon bekannt"):format(word, j.got, j.failed, j.known)
end

local nextBatch

-- Ein Tier ist fertig: mit Nummer, oder nach TRIES Versuchen ohne
local function settle(j, e, disp)
  if e.done or j ~= job then return end
  if not disp then
    e.tries = e.tries + 1
    if e.tries < TRIES then
      e.try()
      return
    end
  end
  e.done = true
  if e.frame then pcall(e.frame.Hide, e.frame) end
  if disp then
    store()[e.npc] = disp
    j.got = j.got + 1
    if ns.ResetTrophies then ns.ResetTrophies() end   -- die Trophäenwand ordnet beim nächsten Zeichnen neu
  else
    j.failed = j.failed + 1
  end
  j.done = j.done + 1
  if j.done % REPORT_EVERY == 0 and j.done < #j.queue then
    say(("%d von %d Tieren abgefragt"):format(j.done, #j.queue))
  end
  j.open = j.open - 1
  if j.open == 0 then ns.After(NEXT_WAIT, function() nextBatch(j) end) end
end

local function start(j, npc)
  local e = { npc = npc, tries = 0 }
  local ok, f = pcall(CreateFrame, "PlayerModel", nil, UIParent)
  if not (ok and f) then
    e.tries = TRIES - 1
    settle(j, e, nil)
    return
  end
  e.frame = f
  pcall(f.SetSize, f, 64, 64)
  pcall(f.SetPoint, f, "BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
  pcall(f.SetAlpha, f, 0)
  if f.EnableMouse then pcall(f.EnableMouse, f, false) end
  -- geladen: Nummer gleich lesen; steht noch 0 da, entscheidet der Ablauf der Wartezeit
  pcall(f.SetScript, f, "OnModelLoaded", function(self)
    local d = readSkin(self)
    if d then settle(j, e, d) end
  end)
  function e.try()
    local attempt = {}
    e.attempt = attempt
    pcall(f.SetCreature, f, npc)
    ns.After(WAIT, function()
      if e.attempt == attempt then settle(j, e, readSkin(f)) end
    end)
  end
  e.try()
end

function nextBatch(j)
  if j ~= job then return end
  if ns.Quiet() then   -- Kampf oder Instanz: warten
    ns.After(QUIET_WAIT, function() nextBatch(j) end)
    return
  end
  if j.pos > #j.queue then
    say(summary(j, "fertig") .. ". Nach /reload stehen sie in den SavedVariables für den Import.")
    job = nil
    return
  end
  local last = math.min(#j.queue, j.pos + BATCH - 1)
  j.open = last - j.pos + 1
  local batch = {}
  for i = j.pos, last do batch[#batch + 1] = j.queue[i] end
  j.pos = last + 1
  for _, npc in ipairs(batch) do start(j, npc) end
end

-- /fhp skins: starten oder, wenn sie läuft, den Stand zeigen; /fhp skins stop: abbrechen; /fhp skins edit,
-- edit reset und standard: gleiches Aussehen gruppieren (Core/Trophies.lua)
function ns.SkinSurvey(msg)
  if not ns.db then return end
  local arg, arg2 = (msg or ""):lower():match("^%s*%S+%s+(%S+)%s*(%S*)")
  if arg == "edit" and arg2 == "reset" then ns.SkinReset() return end
  if arg == "edit" then ns.SkinMergeToggle() return end
  if arg == "standard" then ns.SkinStandard() return end
  if arg == "stop" then
    if not job then say("läuft nicht.") return end
    say(summary(job, "abgebrochen"))
    job = nil
    return
  end
  if job then
    say(("läuft: %d von %d Tieren abgefragt (%d erhoben). /fhp skins stop bricht ab."):format(job.done, #job.queue, job.got))
    return
  end
  local have = store()
  local j = { queue = {}, pos = 1, open = 0, done = 0, got = 0, failed = 0, known = 0 }
  for npc in pairs(D.beasts) do
    if have[npc] then j.known = j.known + 1 else j.queue[#j.queue + 1] = npc end
  end
  table.sort(j.queue)
  if #j.queue == 0 then
    say(("alle %d Tiere haben schon eine Nummer."):format(j.known))
    return
  end
  job = j
  say(("frage %d Tiere ab (je %d zugleich, bis zu %d s je Versuch). /fhp skins stop bricht ab."):format(
    #j.queue, BATCH, WAIT))
  nextBatch(j)
end

-- ---- Lesen im Betrieb (#294) ----
-- Solange der Reiter „Trophäen“ offen ist, liest jedes Addon die Skin-Nummer der Tiere auf der Wand, die noch keine
-- haben (ns.TrophyIndex, „Trophäe unbekannt“), selbst: ohne Kanal-Traffic, ohne Release. Ein einziger Rahmen für das
-- ganze Addon, weil jeder Rahmen Grafikspeicher kostet, auch versteckt (Absturz vom 19.12.2026). Nach den Proben vom
-- 20.12.2026 (docs/technik/api-befunde.md) liefert ein Tier, das der Client noch nicht kennt, beim ersten SetCreature 0
-- oder die Nummer des vorigen Tiers, bringt es dabei aber in den Kreaturen-Cache. Deshalb wird jedes Tier zweimal
-- gesetzt, im Abstand von LIVE_WAIT Sekunden, und gezählt wird nur der zweite Wert, und nur, wenn er nicht 0 ist und
-- nicht die Nummer des vorigen Tiers. Ein Tier nach dem anderen, ein Versuch je Tier und Sitzung (zwei, wenn der erste
-- nur die vorige Nummer zeigte), nie in Kampf oder Instanz (ns.Quiet). Das Ergebnis steht wie
-- bei /fhp skins in ForeverHunterPetsDB.skins: Die Wand nimmt es sofort, der Import des Maintainers bringt es in die
-- Stammdaten. Eine neue Nummer steht einzeln, bis der Maintainer sie eingruppiert. Geteilt wird nichts.
local LIVE_WAIT = 5
local live = { frame = nil, run = nil, tried = {} }

local function liveFrame()
  if live.frame then return live.frame end
  local ok, f = pcall(CreateFrame, "PlayerModel", nil, UIParent)
  if not (ok and f) then return nil end
  pcall(f.SetSize, f, 64, 64)
  pcall(f.SetPoint, f, "BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
  pcall(f.SetAlpha, f, 0)
  if f.EnableMouse then pcall(f.EnableMouse, f, false) end
  live.frame = f
  return f
end

-- nächstes Tier der Wand ohne Nummer: erst die, die in dieser Sitzung noch nicht dran waren, dann die, deren erster
-- Versuch nur die Nummer des vorigen Tiers zeigte (tried = 1, siehe unten)
local function liveNextBeast()
  local idx = ns.TrophyIndex and ns.TrophyIndex()
  local best, again
  for _, f in pairs(idx and idx.fams or {}) do
    for _, npc in ipairs(f.noSkin) do
      if #ns.BeastSkins(npc) == 0 then
        local t = live.tried[npc]
        if not t and (not best or npc < best) then best = npc end
        if t == 1 and (not again or npc < again) then again = npc end
      end
    end
  end
  return best or again
end

local function liveStep(run)
  if run ~= live.run then return end
  if ns.Quiet() then   -- Kampf oder Instanz: warten
    ns.After(QUIET_WAIT, function() liveStep(run) end)
    return
  end
  local npc = liveNextBeast()
  local f = npc and liveFrame()
  if not f then
    live.run = nil
    if live.frame then pcall(live.frame.Hide, live.frame) end
    return
  end
  local before = live.tried[npc]
  live.tried[npc] = before and 2 or true
  pcall(f.Show, f)
  -- Nummer des vorigen Tiers im Rahmen: Kommt nach dem zweiten Versuch genau sie heraus, kann sie stehen geblieben
  -- sein (#131). Dann zählt sie nicht, und das Tier kommt nach den anderen noch einmal dran, wenn ein anderes Modell
  -- im Rahmen steht; bleibt es dabei, beim nächsten Öffnen in einer neuen Sitzung mit frischem Rahmen.
  local prev = readSkin(f)
  -- abgebrochen oder in den Kampf geraten: Das Tier kommt später wieder dran
  local function gone()
    if run == live.run and not ns.Quiet() then return false end
    live.tried[npc] = before
    if run == live.run then ns.After(QUIET_WAIT, function() liveStep(run) end) end
    return true
  end
  pcall(f.SetCreature, f, npc)   -- erster Versuch: bringt das Tier in den Cache, sein Wert zählt nicht
  ns.After(LIVE_WAIT, function()
    if gone() then return end
    pcall(f.SetCreature, f, npc)
    ns.After(LIVE_WAIT, function()
      if gone() then return end
      local d = readSkin(f)
      if d and d ~= prev then
        store()[npc] = d
        if ns.ResetTrophies then ns.ResetTrophies() end
        if ns.TrophiesChanged then ns.TrophiesChanged() end   -- das Tier wandert auf seine Kachel
      elseif d and not before then
        live.tried[npc] = 1
      end
      ns.After(NEXT_WAIT, function() liveStep(run) end)
    end)
  end)
end

-- Reiter „Trophäen“ offen: lesen, was fehlt (läuft es schon, bleibt es dabei)
function ns.SkinLiveStart()
  if not ns.db or live.run then return end
  if not liveNextBeast() then return end
  live.run = {}
  liveStep(live.run)
end

-- Reiter zu: anhalten; ein angefangenes Tier kommt beim nächsten Öffnen wieder dran
function ns.SkinLiveStop()
  live.run = nil
  if live.frame then pcall(live.frame.Hide, live.frame) end
end
