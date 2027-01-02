-- Forever Hunter Pets · Jagderfolge, Logik (#184). Was es zu schaffen gibt, wie gezählt und was gemerkt wird; die
-- Ansicht steht in UI/Feats.lua, die Meldung in UI/FeatAlert.lua. Konzept: docs/konzept/konzept.md, §7.
-- Nur im Entdeckermodus und nur mit der Einstellung „Jagderfolge“ (ns.FeatsOn). Gezählt werden die eigenen Funde, mit
-- „Funde anderer Charaktere“ die des ganzen Kontos (ns.Finds). Nichts davon wird geteilt.
--
-- Gespeichert je Charakter in ForeverHunterPetsCharDB, Kennung → "Zeit;Zahl" (Zeit 0: nachgetragen, ohne Datum; Zahl:
-- die Schwelle, die damals galt):
--   featsDone    aus eigenen Funden geschafft
--   featsShared  nur zusammen mit den anderen Charakteren geschafft; zählt nur, solange „Funde anderer Charaktere“ an
--                ist. Ausschalten blendet aus und löscht nichts.
--   featsNew     [Kennung] = true: nachgetragen und noch nicht angesehen
-- Erreicht bleibt erreicht, auch wenn eine Schwelle steigt oder ein Tier gesperrt wird. Deshalb steht in keinem Titel
-- und in keiner Kennung eine Schwelle, und eine Kennung ändert sich nie, auch nicht mit dem Namen.
local _, ns = ...
local L = ns.L
local D = ns.Data

-- ---- Die Liste ----
local ICONS = "Interface\\Icons\\"
ns.FEATS_ICON = ICONS .. "INV_Misc_Horn_01"   -- Übersicht und Sammelmeldung
-- Reihenfolge vom Maintainer (27.12.2026, #321): erst alles zu Tieren, „Gebiete“ als längste Gruppe zuletzt. Der
-- Schlüssel „prey“ hieß in der Ansicht bis dahin „Besonderes Wild“ und bleibt, weil Kennungen gespeichert sind
ns.FEAT_GROUPS = {
  { key = "found", name = "Found beasts", icon = ICONS .. "ClassIcon_Hunter" },
  { key = "studied", name = "Studied beasts", icon = ICONS .. "Ability_Hunter_BeastTaming" },
  { key = "prey", name = "Special beasts", icon = ICONS .. "INV_Misc_MonsterClaw_04" },
  { key = "abilities", name = "Abilities", icon = ICONS .. "Ability_Hunter_BeastCall02" },
  { key = "zones", name = "Zones", icon = ICONS .. "INV_Misc_Map_01" },
}

-- Gebiete mit „Kundschafter“ und „Revierkenner“ (fünf kamen mit 1.11.0 dazu): uiMapID → Zahl für „gefunden“ und „studiert“. Dabei sind nur Gebiete, deren allgemeine
-- Tiere sicher bekannt sind; die Zahl liegt knapp darunter. Ein weiteres Gebiet ist eine weitere Zeile. Vor jedem
-- Release nachrechnen (docs/konzept/konzept.md, §7).
local ZONES = {
  [1412] = 15,   -- Mulgore
  [1413] = 20,   -- Brachland
  [1417] = 6,    -- Arathihochland
  [1418] = 8,    -- Ödland
  [1420] = 8,    -- Tirisfal
  [1421] = 5,    -- Silberwald
  [1424] = 8,    -- Vorgebirge des Hügellands
  [1425] = 5,    -- Hinterland
  [1426] = 12,   -- Dun Morogh
  [1429] = 10,   -- Wald von Elwynn
  [1431] = 10,   -- Dämmerwald
  [1432] = 10,   -- Loch Modan
  [1433] = 5,    -- Rotkammgebirge
  [1434] = 20,   -- Schlingendorntal
  [1436] = 10,   -- Westfall
  [1437] = 15,   -- Sumpfland
  [1438] = 15,   -- Teldrassil
  [1439] = 14,   -- Dunkelküste
  [1440] = 10,   -- Ashenvale
  [1442] = 5,    -- Steinkrallengebirge
  [1449] = 5,    -- Un'Goro
  [2548] = 16,   -- Name noch nicht erfasst; nennt ihn auch der Client nicht, fehlt das Gebiet
}
ns.FEAT_ZONES = ZONES

-- Was zu einem Gebiet passt, steht in Core/ZoneFeats.lua (#325). { Kennung, Gruppe, Name, was zählt, Zahl, Jagdpunkte }
local LIST = {
  -- dieselben Zahlen wie „Studierte Tiere“ (Maintainer, 26.12.2026); Finden ist leichter, deshalb 3 und 5 erst später
  { "found.encounter", "found", "First Encounter", "found", 1, 1 },
  { "found.sharp", "found", "Keen Eye", "found", 20, 1 },
  { "found.trails", "found", "Trail Seeker", "found", 50, 1 },
  { "found.far", "found", "Well Traveled", "found", 100, 1 },
  { "found.wanderer", "found", "World Wanderer", "found", 200, 3 },
  { "found.wild", "found", "Eye of the Wild", "found", 350, 5 },
  { "studied.owner", "studied", "Beast Owner", "studied", 1, 1 },
  { "studied.friend", "studied", "Beast Friend", "studied", 20, 1 },
  { "studied.connoisseur", "studied", "Beast Connoisseur", "studied", 50, 1 },
  { "studied.scholar", "studied", "Beast Scholar", "studied", 100, 3 },
  { "studied.expert", "studied", "Beast Expert", "studied", 200, 5 },
  { "studied.lord", "studied", "Lord of Beasts", "studied", 350, 5 },
  { "prey.strong", "prey", "Strong Prey", "elite", 5, 3 },
  { "prey.mighty", "prey", "Mighty Prey", "elite", 10, 3 },
  { "prey.colossal", "prey", "Colossal Prey", "elite", 15, 5 },
  { "prey.sight", "prey", "Rare Sight", "rare", 1, 1 },
  { "prey.seeker", "prey", "Seeker of the Rare", "rare", 5, 3 },
  { "prey.legend", "prey", "Legend Hunter", "rare", 15, 5 },
  { "abilities.student", "abilities", "Eager Student", "ranks", 10, 1 },
  { "abilities.teacher", "abilities", "Master Teacher", "ranks", 25, 3 },
  { "abilities.wise", "abilities", "Wise Master Teacher", "ranks", 50, 3 },
  { "abilities.encyclopedia", "abilities", "Walking Encyclopedia", "ranks", 75, 5 },
  { "zones.lord", "zones", "Lord of the Hunting Grounds", "rangers", 5, 5 },
  { "zones.prince", "zones", "Prince of the Hunting Grounds", "rangers", 10, 5 },
}
ns.FEAT_LIST = LIST

-- ---- Jägerrang (#181) ----
-- Ein Titel nach den Jagdpunkten (Maintainer, 26.12.2026; vorher nach gefundenen Tieren). Immer gerechnet, nie
-- gespeichert oder geteilt; weil Geschafftes gespeichert ist, sinkt er mit neuen Tierdaten trotzdem nicht. Kommen
-- Jagderfolge dazu, bleiben die Schwellen, sonst fiele jemand zurück; Platz nach oben ist für weitere Ränge.
local HUNTER_RANKS = {
  { at = 0, name = "Tracker" },
  { at = 15, name = "Stalker" },
  { at = 40, name = "Warden" },
  { at = 80, name = "Big Game Hunter" },
  { at = 125, name = "Veteran of the Hunt" },
  { at = 200, name = "Master of the Wild" },   -- seit #325
}
ns.HUNTER_RANKS = HUNTER_RANKS
-- Rang zu so vielen Jagdpunkten und der nächste (nil beim höchsten): je { at = Schwelle, name = Schlüssel in L }
function ns.HunterRank(points)
  local i = 1
  while HUNTER_RANKS[i + 1] and (points or 0) >= HUNTER_RANKS[i + 1].at do i = i + 1 end
  return HUNTER_RANKS[i], HUNTER_RANKS[i + 1]
end

-- Alle Jagderfolge: { id, group, title, what, at, points, map, label, kind, npc, tame }, in der Reihenfolge der Ansicht. Neu
-- gebaut bei jedem Aufruf, weil der Client den Namen eines Gebiets nennt (und damit, ob es dabei ist). map und label nur
-- bei den Jagderfolgen eines Gebiets; label ist der Name ohne das Gebiet, für die Zeile auf dessen Karte (#321). kind
-- oder npc nur bei denen aus Core/ZoneFeats.lua, tame dort bei einem Tier, das man zähmen muss (#332).
function ns.Feats()
  local out = {}
  local function add(id, group, title, what, at, points, map, label)
    out[#out + 1] = { id = id, group = group, title = title, what = what, at = at, points = points, map = map, label = label }
    return out[#out]
  end
  local maps, names, key = {}, {}, {}
  for _, t in ipairs({ ZONES, ns.ZONE_FEATS }) do
    for map in pairs(t) do
      local name = not names[map] and ns.ClientZoneName(map)
      if name then maps[#maps + 1] = map; names[map] = name; key[map] = ns.W and ns.W.SortKey(name) or name end
    end
  end
  table.sort(maps, function(x, y)
    if key[x] ~= key[y] then return key[x] < key[y] end   -- „Dämmerwald“ vor „Dun Morogh“
    return x < y
  end)
  for _, f in ipairs(LIST) do
    add(f[1], f[2], L[f[3]], f[4], f[5], f[6])
    if f[1] == "zones.prince" then
      for _, map in ipairs(maps) do
        if ZONES[map] then
          add("scout." .. map, "zones", (L["Scout: %s"]):format(names[map]), "zoneFound", ZONES[map], 1, map, L["Scout"])
          add("ranger." .. map, "zones", (L["Ranger: %s"]):format(names[map]), "zoneStudied", ZONES[map], 3, map, L["Ranger"])
        end
        for _, z in ipairs(ns.ZONE_FEATS[map] or {}) do
          local title = L[z.name]
          if z.kind then
            add("group." .. map .. "." .. z.kind, "zones", title, "zoneGroup", z.at, z.points, map, title).kind = z.kind
          else
            -- Stellt sich das gesuchte Tier als nicht zähmbar heraus, lässt sich der Jagderfolg nicht mehr schaffen:
            -- Er verschwindet, wer ihn hat, behält ihn
            local id = (z.tame and "tame." or "beast.") .. map .. "." .. z.npc
            if not ns.Blocked(z.npc, map) or ns.FeatDone(id) then
              local f = add(id, "zones", title, z.tame and "zoneTame" or "zoneBeast", 1, z.points, map, title)
              f.npc, f.tame = z.npc, z.tame
            end
          end
        end
      end
    end
  end
  return out
end

-- Der Satz unter dem Titel: was zu tun ist
local GOALS = {
  studied = { "Study %d beasts", "Study a beast" },
  zoneFound = { "Find %d beasts in this zone" },
  zoneStudied = { "Study %d beasts in this zone" },
  rangers = { "Achieve “Ranger” in %d zones" },
  ranks = { "Discover %d ranks" },
  elite = { "Study %d elite beasts" },
  rare = { "Find %d rare beasts", "Find a rare beast" },
  found = { "Find %d beasts", "Find a beast" },
}
function ns.FeatGoal(f, at)
  if f.npc then return (f.tame and L["Tame: %s"] or L["Wanted: %s"]):format(ns.BeastName(f.npc)) end
  if f.kind then return (L[ns.FEAT_KINDS[f.kind].goal]):format(at or f.at) end
  local g = GOALS[f.what]
  at = at or f.at
  if at == 1 and g[2] then return L[g[2]] end
  return (L[g[1]]):format(at)
end

-- ---- Gelten Jagderfolge gerade? ----
function ns.FeatsOn()
  return ns.Discovering() and ns.char.feats ~= false
end

-- ---- Zählen ----
-- Ein Durchgang über die eigenen Funde (ns.Finds). „Gefunden“ und „studiert“ heißt dasselbe wie im Reiter „Gebiet“:
-- found ist die Summe der Gesamtzeile (ns.ZoneTallies), zoneFound[map] und zoneStudied[map] der Stand je Gebiet
-- (ns.BeastStatus). studied zählt wie der Reiter „Trophäen“ jedes studierte Tier (ns.Studied), auch ohne Fundort. Ein
-- Tier mit „Rar-Elite“ zählt als Elite und als rar. Ränge mit Angriffstempo, wie im Reiter „Gebiet“. zoneGroup[map] und
-- zoneBeast[npc] gehören zu Core/ZoneFeats.lua (#325): wie viele der Gruppe dort gefunden sind, und das gesuchte Tier.
-- zoneTame[npc] ist die eigene Zähmung (ns.TamedOwn, #332): Anders als bei „studiert“ reicht Wildtierkunde hier nicht.
local function fits(kind, npc)
  local k = ns.FEAT_KINDS[kind]
  if k.npcs then return k.npcs[npc] == true end
  if k.elite then
    local cls = (ns.BeastInfo(npc) or {}).cls
    return cls == 1 or cls == 2 or cls == 3
  end
  local fam = ns.BeastFamily(npc)
  if k.notFam then return fam ~= nil and fam ~= k.notFam end
  return fam == k.fam
end
function ns.FeatCounts()
  local c = { found = 0, studied = 0, ranks = 0, elite = 0, rare = 0, zoneFound = {}, zoneStudied = {}, zoneGroup = {}, zoneBeast = {}, zoneTame = {} }
  local finds = ns.Finds() or {}
  local function plus(t, map) t[map] = (t[map] or 0) + 1 end
  for npc, maps in pairs(finds.loc or {}) do
    local any = false
    for map in pairs(maps) do
      local st = ns.BeastStatus(npc, map)
      if st == "found" or st == "known" then
        any = true
        plus(c.zoneFound, map)
        if st == "known" then plus(c.zoneStudied, map) end
        for _, z in ipairs(ns.ZONE_FEATS[map] or {}) do
          if z.npc == npc and not z.tame then c.zoneBeast[npc] = 1 elseif z.kind and fits(z.kind, npc) then plus(c.zoneGroup, map) end
        end
      end
    end
    if any then
      c.found = c.found + 1
      if ns.IsRare(ns.BeastInfo(npc) or {}) then c.rare = c.rare + 1 end
    end
  end
  for _, list in pairs(ns.ZONE_FEATS) do
    for _, z in ipairs(list) do
      if z.tame and ns.TamedOwn(z.npc) then c.zoneTame[z.npc] = 1 end
    end
  end
  local cand, ranks = {}, {}
  for _, t in ipairs({ D.beasts, finds.loc or {}, finds.lore or {} }) do
    for npc in pairs(t) do cand[npc] = true end
  end
  for npc in pairs(cand) do
    if ns.Studied(npc) and not ns.Blocked(npc) then
      c.studied = c.studied + 1
      local cls = (ns.BeastInfo(npc) or {}).cls
      if cls == 1 or cls == 2 or cls == 3 then c.elite = c.elite + 1 end
      for _, e in ipairs(ns.TeachInfo(npc, true) or {}) do
        if e.a.source == "tame" and not ranks[e.r] then
          ranks[e.r] = true
          c.ranks = c.ranks + 1
        end
      end
    end
  end
  return c
end

-- ---- Was geschafft ist ----
local function entry(store, id)
  local v = store and store[id]
  if type(v) ~= "string" then return nil end
  local t, at = v:match("^(%d+);(%d+)$")
  return t and { time = tonumber(t), at = tonumber(at) } or nil
end
-- { time = Zeit oder 0, at = Schwelle von damals } oder nil. Mit „Funde anderer Charaktere“ geht der Eintrag vor, der
-- schon mit ihnen da war: Er ist der ältere, das Datum springt also nicht, wenn man es später auch selbst schafft.
function ns.FeatDone(id)
  local c = ns.char
  if not c then return nil end
  return c.shareFinds == true and entry(c.featsShared, id) or entry(c.featsDone, id)
end

-- Summe der Jagdpunkte, aus ihr folgt der Jägerrang
function ns.FeatPoints(feats)
  local sum = 0
  for _, f in ipairs(feats or ns.Feats()) do
    if ns.FeatDone(f.id) then sum = sum + f.points end
  end
  return sum
end

-- Stand eines Jagderfolgs zu gezählten Funden. „In 5 Gebieten studiert“ zählt die geschafften Revierkenner, nicht die
-- Gebiete neu: So bleibt es stimmig, wenn eine Zahl je Gebiet steigt. own: nur die aus eigenen Funden.
local function rangers(feats, own)
  local n = 0
  for _, f in ipairs(feats) do
    if f.what == "zoneStudied" and (own and entry(ns.char.featsDone, f.id) or not own and ns.FeatDone(f.id)) then
      n = n + 1
    end
  end
  return n
end
function ns.FeatValue(f, counts, feats, own)
  if f.what == "rangers" then return rangers(feats or ns.Feats(), own) end
  if f.map then return counts[f.what][f.npc or f.map] or 0 end
  return counts[f.what] or 0
end

-- ---- Prüfen und merken ----
-- late: Was dabei neu ist, gilt als nachgetragen (kein Datum, eine Sammelmeldung). Liefert die neu gültigen.
local function check(late)
  local char = ns.char
  local shared = char.shareFinds == true
  local feats = ns.Feats()
  local own = shared and ns.OnlyOwnFinds(ns.FeatCounts) or ns.FeatCounts()
  local all = shared and ns.FeatCounts() or nil
  local stamp = late and 0 or time()
  local fresh = {}
  local function put(store, f)
    char[store] = char[store] or {}
    char[store][f.id] = stamp .. ";" .. f.at
  end
  local function look(f)
    local had = ns.FeatDone(f.id)
    if not entry(char.featsDone, f.id) and ns.FeatValue(f, own, feats, true) >= f.at then
      put("featsDone", f)
    elseif all and not had and ns.FeatValue(f, all, feats) >= f.at then
      put("featsShared", f)
    end
    -- Neu ist, was vorher nicht galt. Wer etwas erst mit den anderen Charakteren und später selbst schafft, bekommt
    -- keine zweite Meldung; hat er „Funde anderer Charaktere“ inzwischen aus, ist es für ihn neu.
    if not had and ns.FeatDone(f.id) then
      fresh[#fresh + 1] = f
      if late then
        char.featsNew = char.featsNew or {}
        char.featsNew[f.id] = true
      end
    end
  end
  for _, f in ipairs(feats) do if f.what ~= "rangers" then look(f) end end
  for _, f in ipairs(feats) do if f.what == "rangers" then look(f) end end   -- erst, wenn alle Gebiete geprüft sind
  return fresh
end

-- Wann: nach einem eigenen Fund oder einer eigenen Studie (ns.FeatsTouched, mehrere kurz nacheinander zusammen), einmal
-- nach dem Einloggen und wenn Entdeckermodus, „Funde anderer Charaktere“ oder „Jagderfolge“ umgeschaltet wird
-- (nachgetragen). Beim Einloggen läuft alles einmal durch: Das deckt den ersten Start, eine neue Version und geänderte
-- Zahlen ab. Im Kampf nie, dann danach. Bis das Einloggen geprüft ist, löst ein Fund nichts aus – sonst käme alles
-- Alte als eben geschafft.
local LOGIN_DELAY, SOON = 8, 2
local pending, ready, waiting   -- pending: "live" oder "late"

local function run()
  waiting = false
  if not pending then return end
  if not ns.FeatsOn() then pending = nil; return end
  if ns.InCombat() then return end   -- geht mit PLAYER_REGEN_ENABLED weiter
  local late = pending == "late"
  pending = nil
  local before = ns.HunterRank(ns.FeatPoints())
  local fresh = check(late)
  if #fresh > 0 and ns.AnnounceFeats then
    -- Ein neuer Jägerrang meldet sich nur mit dem Jagderfolg, der ihn eben gebracht hat, nicht mit Nachgetragenem
    local points = ns.FeatPoints()
    local rank = ns.HunterRank(points)
    ns.SafeCall("feats", ns.AnnounceFeats, fresh, late, not late and rank ~= before and rank or nil, points)
  end
  if ns.RefreshFeats then ns.SafeCall("feats", ns.RefreshFeats) end
end

local function queue(mode)
  if not ready or not ns.FeatsOn() then return end
  if mode == "late" or not pending then pending = mode end
  if waiting then return end
  waiting = true
  ns.After(SOON, function() ns.SafeCall("feats", run) end)
end
function ns.FeatsTouched() queue("live") end

-- Beim Öffnen des Reiters: gleich prüfen, damit nichts mit voller Zahl als offen dasteht
function ns.CheckFeatsNow()
  if not ready then return end
  pending = pending or "late"
  ns.SafeCall("feats", run)
end

ns.OnModeChanged(function() queue("late") end)
ns.On("PLAYER_REGEN_ENABLED", function() if pending then ns.SafeCall("feats", run) end end)
ns.On("PLAYER_LOGIN", function()
  ns.After(LOGIN_DELAY, function()
    ready = true
    pending = "late"
    ns.SafeCall("feats", run)
  end)
end)
