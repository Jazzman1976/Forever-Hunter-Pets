-- Forever Hunter Pets · Beobachtungen beim Zähmen: was ein Tier wirklich mitbringt.
-- Ablauf laut Zähm-Probe (docs/technik/api-befunde.md): Zu Beginn von „Wildtier zähmen“ (1515)
-- ist das Tier noch das Ziel – nur dessen GUID trägt die NPC-ID, die des Pets nicht. Nach dem Kanal kommt
-- zweimal UNIT_PET; erst beim zweiten steht das Zauberbuch des neuen Pets bereit.
--
-- Gespeichert wird kontoweit in ForeverHunterPetsDB.obs, je Zähmung eine Zeichenkette
-- „npc;stufe;zauberIDs;tempo;zeit;melder“ (Zauber-IDs durch Kommas, Tempo mit einer Nachkommastelle,
-- Zeit in Sekunden seit 1970). Der Melder ist ein Kürzel aus acht Hexziffern (Core/Comm.lua), bei eigenen
-- Beobachtungen das des eigenen Charakters (ForeverHunterPetsDB.myReps); Namen werden nicht gespeichert.
local _, ns = ...
local L = ns.L
local D = ns.Data

local TAME_BEAST = 1515
-- Ein neues Pet gilt nur als gezähmt, wenn es kurz nach dem Ende des Kanals da ist (#105, bis 0.12.0-beta 45 s ab
-- Beginn): Laut Zähm-Probe kommt es 0,1 s danach, 10 s reichen für Latenz und Last, aber nicht, um ein anderes Pet
-- zu holen. Kommt das Ende nie, verfällt die Zähmung 30 s nach Beginn (Kanal 20 s plus Puffer).
local WAIT_STOP = 10
local WAIT_START = 30
local WAIT_RANK = 5      -- Sekunden, die die Chatzeile höchstens auf nachgeladene Ränge wartet (#17)
local RETRY = 0.5

-- ---- Zauber-ID → Fähigkeit und Rang ----
-- Nur, was man von Tieren lernt: Knurren und Co. hat jedes Pet vom Tierausbilder, das sagt nichts über das Tier.
local bySpell
ns.OnAbilitiesChanged(function() bySpell = nil end)
local function spellIndex()
  if not bySpell then
    bySpell = {}
    for _, a in ipairs(D.abilities) do
      if a.source == "tame" and ns.Learnable(a) then
        for _, r in ipairs(a.ranks) do bySpell[r.id] = { a = a, r = r } end
      end
    end
  end
  return bySpell
end

-- Zauber-ID → Tempo-Fähigkeit (Angriffstempo, #189): der passive Zauber im Zauberbuch des Pets
local byTrait
ns.OnAbilitiesChanged(function() byTrait = nil end)
local function traitIndex()
  if not byTrait then
    byTrait = {}
    for _, a in ipairs(D.abilities) do
      local r = a.kind == "trait" and a.ranks[1]
      if r and r.id and r.id > 0 then byTrait[r.id] = { a = a, r = r } end
    end
  end
  return byTrait
end

-- Steht der Zauber als Rang irgendeiner Fähigkeit in der Liste (auch Knurren und Co.)?
local allSpells
ns.OnAbilitiesChanged(function() allSpells = nil end)
local function knownSpell(id)
  if not allSpells then
    allSpells = {}
    for _, a in ipairs(D.abilities) do
      for _, r in ipairs(a.ranks) do allSpells[r.id] = true end
    end
  end
  return allSpells[id] == true
end
ns.IsKnownSpell = knownSpell

-- Zeigt die Zähmung einen Zauber, den hier noch keine Fähigkeit kennt (#114)? Etwa ein höherer Rang oder eine
-- Fähigkeit, die noch niemand erhoben hat. Solche Zähmungen werden gespeichert und geteilt, aber sie widerlegen
-- nichts und zählen nicht als „lehrt nichts“: Der unbekannte Zauber kann genau der fehlende Rang sein.
function ns.HasUnknownSpell(o)
  for id in pairs(o.spells) do
    if not knownSpell(id) then return true end
  end
  return false
end

-- ---- Gespeicherte Beobachtungen, ausgepackt je NPC ----
-- byNpc[npc] = { { npc, level, spells = { [id] = true }, speed, time, rep, own }, … }
local byNpc, keys
local classes, classesOf, classesN   -- Einordnung fürs Teilen (#235, ns.ShareClasses)
local function parse(s)
  if type(s) ~= "string" then return nil end
  -- Felder, die eine neuere Version hinten anhängt, bleiben unbeachtet (Protokollregel in Core/Comm.lua)
  local npc, level, spells, speed, t, rep, rest = s:match("^(%d+);(%d+);([%d,]*);([%d%.]*);(%d*);(%x*)(.*)$")
  if not npc or (rest ~= "" and rest:sub(1, 1) ~= ";") then return nil end
  local o = { npc = tonumber(npc), level = tonumber(level), spells = {}, speed = tonumber(speed), time = tonumber(t), rep = rep }
  for id in spells:gmatch("%d+") do o.spells[tonumber(id)] = true end
  o.own = rep == "" or (ns.db and ns.db.myReps and ns.db.myReps[rep]) and true or false
  return o
end
ns.ParseObservation = parse

local function index()
  if byNpc then return byNpc end
  byNpc, keys = {}, {}
  for _, s in ipairs((ns.db and ns.db.obs) or {}) do
    local o = parse(s)
    if o then
      byNpc[o.npc] = byNpc[o.npc] or {}
      table.insert(byNpc[o.npc], o)
      keys[o.rep .. ":" .. o.npc .. ":" .. (o.time or 0)] = true
    end
  end
  return byNpc
end

function ns.ObservationsChanged()
  byNpc, classes = nil, nil
  if ns.ShowConfChanged then ns.ShowConfChanged() end
end

-- Alle Zähmungen eines Tiers (eigene und fremde), ausgepackt: { { npc, level, spells, speed, time, rep, own }, … }
function ns.ObservationsOf(npcId)
  return index()[npcId] or {}
end

function ns.ObservationCount()
  return #((ns.db and ns.db.obs) or {})
end

-- Speicher voll (#61): die n ältesten fremden Zähmungen verdrängen; liefert, wie viele es waren
function ns.DropOldObservations(n)
  local dropped = ns.DropOldestForeign((ns.db and ns.db.obs) or {}, parse, n)
  if dropped > 0 then ns.ObservationsChanged() end
  return dropped
end

-- Nimmt eine fremde Beobachtung auf (vom Teilen im Spiel). Doppelte – gleicher Melder, gleiches Tier,
-- gleiche Zeit – fallen weg. Liefert true, wenn sie neu war.
function ns.AddObservation(s)
  local o = parse(s)
  if not o or o.own then return false end
  index()
  local key = o.rep .. ":" .. o.npc .. ":" .. (o.time or 0)
  if keys[key] then return false end
  ns.db.obs = ns.db.obs or {}
  table.insert(ns.db.obs, s)
  keys[key] = true
  byNpc[o.npc] = byNpc[o.npc] or {}
  table.insert(byNpc[o.npc], o)
  return true
end

-- Was eine einzelne Zähmung über einen Rang sagt: „seen“, „refuted“ oder nil. Widerlegt ist ein Rang
-- nur, wenn die Stufe beim Zähmen für ihn reichte; das Angriffstempo hängt nicht an der Stufe.
-- Das Angriffstempo zählt nur nach dem Zauberbuch (#189): Steht sein Zauber darin, ist es gesehen, sonst
-- widerlegt. Das gemessene Tempo (o.speed) verfälschen Buffs des Jägers, es wird nicht ausgewertet.
local function verdict(o, a, r)
  if not ns.Learnable(a) then
    if not (r.id and r.id > 0) then return nil end
    return o.spells[r.id] and "seen" or "refuted"
  end
  if o.spells[r.id] then return "seen" end
  -- Das Zauberbuch zeigt nur den höchsten Rang. Hat das Tier einen höheren Rang derselben Fähigkeit,
  -- sagt das nichts über diesen: dieselbe Art lehrt auf niedrigerer Stufe womöglich genau ihn.
  for _, x in ipairs(a.ranks) do
    if x.rank > r.rank and o.spells[x.id] then return nil end
  end
  -- Kein oder nur ein niedrigerer Rang, obwohl die Stufe reicht: widerlegt. Die Fähigkeiten hängen an der
  -- NPC-ID, nur der Rang an der Stufe (Classic; in Forever bisher bestätigt). Ein unbekannter Zauber kann ein
  -- höherer Rang dieser Fähigkeit sein, dann sagt die Zähmung nichts (#114). Ein Rang ohne Pet-Stufe (aus einem
  -- Zauberbuch oder aus fremden Zähmungen, #103) widerlegt nichts: Man weiß nicht, ab welcher Stufe er käme.
  if not r.level then return nil end
  if o.level >= r.level and not ns.HasUnknownSpell(o) then return "refuted" end
  return nil
end

-- Alle Zähmungen eines Tiers zusammen. Eigene gelten als bewiesen, gesehen wie nicht gesehen, und gehen
-- allem Fremden vor (Wunsch des Nutzers, 16.10.2026). Fremde gelten ab ns.FOREIGN_SURE verschiedenen Meldern
-- (Core/Init.lua, wie in tools/build-data.mjs) als gesehen bzw. widerlegt; unter Fremden geht gesehen vor widerlegt.
-- Ab ns.FOREIGN_UNSURE Meldern, die ihn sahen, und ohne fremden Widerspruch gilt ein Rang als unsicher (#103):
-- gezeigt nur mit „Unsichere Angaben zeigen“, wie unsichere Paare aus den Daten. Widersprechen sich Zähmungen,
-- meldet das der Generator. Die Melder müssen dabei über mindestens zwei verschiedene Absender gekommen sein (#15,
-- ns.ViaDistinct in Core/Comm.lua).
local function enough(reps, n, need)
  if n < (need or ns.FOREIGN_SURE) then return false end
  return not ns.ViaDistinct or ns.ViaDistinct(reps)
end
function ns.Observed(npcId, a, r)
  local list = index()[npcId]
  if not list then return nil end
  local ownSeen, ownRefuted = false, false
  local seen, refuted, nSeen, nRefuted = {}, {}, 0, 0
  for _, o in ipairs(list) do
    local v = verdict(o, a, r)
    if o.own then
      if v == "seen" then ownSeen = true elseif v == "refuted" then ownRefuted = true end
    elseif v == "seen" and not seen[o.rep] then
      seen[o.rep] = true; nSeen = nSeen + 1
    elseif v == "refuted" and not refuted[o.rep] then
      refuted[o.rep] = true; nRefuted = nRefuted + 1
    end
  end
  if ownSeen then return "seen" end
  if ownRefuted then return "refuted" end
  if enough(seen, nSeen) then return "seen" end
  if nSeen == 0 and enough(refuted, nRefuted) then return "refuted" end
  if nRefuted == 0 and enough(seen, nSeen, ns.FOREIGN_UNSURE) then return "unsure" end
  return nil
end

-- Reichen diese fremden Melder { [rep] = true } (n verschiedene)? Dieselbe Schwelle wie oben, etwa für fremde
-- Zähmungen, die gar keinen Rang zeigten („lehrt nichts“, #40); need: eine andere Schwelle (ns.FOREIGN_UNSURE)
function ns.ForeignEnough(reps, n, need)
  return enough(reps, n, need)
end

-- Belegung fremder Melder { [rep] = true } (n verschiedene), für jede Datenart gleich (#136): ns.CONF_SURE ab
-- ns.FOREIGN_SURE, ns.CONF_UNSURE ab ns.FOREIGN_UNSURE, sonst nil
function ns.ForeignConf(reps, n)
  if enough(reps, n) then return ns.CONF_SURE end
  if enough(reps, n, ns.FOREIGN_UNSURE) then return ns.CONF_UNSURE end
  return nil
end

-- Wird Fremdes mit dieser Belegung gezeigt? Unsicheres nur mit „Unsichere Angaben zeigen“ (#136)
function ns.ForeignShown(conf)
  return conf ~= nil and ns.ShowConf(conf)
end

-- Belegung nach Beobachtungen: gesehen → belegt, widerlegt → ausgeblendet, unsicher → höchstens unsicher, sonst wie
-- in den Daten
function ns.EffectiveConf(npcId, a, r, conf)
  local o = ns.Observed(npcId, a, r)
  if o == "seen" then return ns.CONF_SURE end
  if o == "refuted" then return ns.CONF_REFUTED end
  -- unsicher nach Zähmungen: nur, wo die Daten nichts Besseres wissen
  if o == "unsure" then return math.min(conf or ns.CONF_UNSURE, ns.CONF_UNSURE) end
  return conf or ns.CONF_SURE
end

-- Ränge, die Beobachtungen bei einem Tier zeigen (auch über die Daten hinaus): { { a, r, conf }, … }; conf ist
-- belegt (gesehen) oder unsicher (ab ns.FOREIGN_UNSURE fremden Meldern, #103)
local OBSERVED_CONF = { seen = ns.CONF_SURE, unsure = ns.CONF_UNSURE }
function ns.ObservedExtra(npcId)
  local list = index()[npcId]
  if not list then return nil end
  local out, have = {}, {}
  local idx = spellIndex()
  local function try(a, r)
    if have[r] then return end
    local conf = OBSERVED_CONF[ns.Observed(npcId, a, r)]
    if conf and r.conf then conf = math.max(conf, r.conf) end   -- ein unsicherer Rang macht das Paar unsicher (#136)
    if conf then
      have[r] = true
      out[#out + 1] = { a = a, r = r, conf = conf }
    end
  end
  local traits = traitIndex()
  for _, o in ipairs(list) do
    for id in pairs(o.spells) do
      local x = idx[id] or traits[id]
      if x then try(x.a, x.r) end
    end
  end
  return out
end

-- Tiere, bei denen Beobachtungen diesen Rang zeigen: { { id = npcId, conf = belegt oder unsicher }, … }
function ns.ObservedTeachers(a, r)
  local out = {}
  if a.source ~= "tame" and ns.Learnable(a) then return out end
  for npc, list in pairs(index()) do
    for _, o in ipairs(list) do
      if verdict(o, a, r) == "seen" then
        local conf = OBSERVED_CONF[ns.Observed(npc, a, r)]
        if conf and r.conf then conf = math.max(conf, r.conf) end   -- wie oben (#136)
        if conf then out[#out + 1] = { id = npc, conf = conf } end
        break
      end
    end
  end
  return out
end

-- ---- Einordnen fürs Teilen (#235) ----
-- Jede gespeicherte Zähmung bekommt eine Gruppe, gegen die Stammdaten (ns.DataTeaches, ohne Beobachtungen):
--   "dev"  Abweichung: zeigt einen unbekannten Zauber (#114), einen Rang, den das Tier laut Stammdaten nicht lehrt,
--          oder widerlegt einen, den es lehrt (gleiche Regel wie verdict). Verglichen wird nur, wozu die Stammdaten
--          bei diesem Tier etwas sagen: Ränge, wenn sie dort lernbare Ränge kennen, das Angriffstempo, wenn sie
--          dort eins kennen. Viele Tiere stehen ganz ohne Lehre darin, das ist keine Abweichung.
--   "sure" sicher belegt: alles, was die Zähmung zeigt, steht so in den Stammdaten (belegt, ohne drittes Feld),
--          oder das Tier hat ns.FOREIGN_SURE Melder über mindestens zwei Absender (eigene zählen als eigener Absender,
--          fremde über ns.ViaDistinct). Gezählt wird je Tier, nicht je Stufe.
--   "open" alles andere: noch nicht sicher belegt.
-- Liefert { { s = Zeile, o = ausgepackt, class = … }, … } in der Reihenfolge von ForeverHunterPetsDB.obs; gerechnet
-- wird erst bei Bedarf und nur neu, wenn sich Zähmungen oder Fähigkeiten geändert haben.
ns.OnAbilitiesChanged(function() classes = nil end)

local function classify(o, sureNpc)
  if ns.HasUnknownSpell(o) then return "dev" end
  local base = ns.DataTeaches and ns.DataTeaches(o.npc) or {}
  local listed, hasLearn, hasTrait = {}, false, false
  for _, x in ipairs(base) do
    listed[x.r] = x.conf or 1
    if ns.Learnable(x.a) then hasLearn = true else hasTrait = true end
  end
  for _, x in ipairs(base) do
    if verdict(o, x.a, x.r) == "refuted" then return "dev" end
  end
  local idx, traits, sure = spellIndex(), traitIndex(), hasLearn
  for id in pairs(o.spells) do
    local x, learn = idx[id], true
    if not x then x, learn = traits[id], false end
    if x then
      local conf = listed[x.r]
      if not conf and ((learn and hasLearn) or (not learn and hasTrait)) then return "dev" end
      if conf ~= 1 then sure = false end
    end
  end
  if sure or sureNpc[o.npc] then return "sure" end
  return "open"
end

function ns.ShareClasses()
  local obs = (ns.db and ns.db.obs) or {}
  if classes and classesOf == obs and classesN == #obs then return classes end
  -- Melder je Tier: eigene und fremde getrennt
  local reps = {}
  for _, s in ipairs(obs) do
    local o = parse(s)
    if o then
      local r = reps[o.npc] or { n = 0, own = false, foreign = {} }
      reps[o.npc] = r
      if o.own then
        if not r.own then r.own = true; r.n = r.n + 1 end
      elseif not r.foreign[o.rep] then
        r.foreign[o.rep] = true; r.n = r.n + 1
      end
    end
  end
  local sureNpc = {}
  for npc, r in pairs(reps) do
    if r.n >= ns.FOREIGN_SURE and (r.own or not ns.ViaDistinct or ns.ViaDistinct(r.foreign)) then sureNpc[npc] = true end
  end
  classes = {}
  for _, s in ipairs(obs) do
    local o = parse(s)
    if o then classes[#classes + 1] = { s = s, o = o, class = classify(o, sureNpc) } end
  end
  classesOf, classesN = obs, #obs
  return classes
end

-- ---- Zähmen mitverfolgen ----
local pending   -- { npc, level, started }

-- NPC-ID aus einer GUID wie „Creature-0-5250-0-12-525-0000ABCDEF“; nil für Spieler, Pets und Geheimes.
-- Auch Sichtung und Tooltip nehmen sie (#67).
local function npcFromGuid(guid)
  guid = ns.clean(guid)
  if type(guid) ~= "string" then return nil end
  local kind, _, _, _, _, id = strsplit("-", guid)
  if kind ~= "Creature" then return nil end
  return tonumber(id)
end
ns.NpcFromGuid = npcFromGuid

local function petSpells()
  local SB = C_SpellBook
  if not (SB and SB.HasPetSpells and SB.GetSpellBookItemInfo) then return nil end
  local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet
  local ok, n = pcall(SB.HasPetSpells)
  n = ok and tonumber(ns.clean(n)) or 0
  if n == 0 then return nil end   -- beim ersten UNIT_PET ist das Zauberbuch noch leer
  local ids = {}
  for i = 1, math.min(n, 40) do
    local ok2, info = pcall(SB.GetSpellBookItemInfo, i, bank)
    info = ok2 and ns.clean(info)
    local id = type(info) == "table" and tonumber(ns.clean(info.spellID))
    if id then ids[#ids + 1] = id end   -- Begleiterbefehle haben keine Zauber-ID
  end
  table.sort(ids)
  return ids
end

-- ---- Meldung „Entdeckt“ (#51) ----
-- Nur im Entdeckermodus und nur für die Zone, in der man zähmte. Vorher (bevor Zelle, Zone und Zähmung
-- gespeichert sind) und nachher dieselbe Zählung wie im Reiter „Gebiet“ (ns.ZoneProgress), damit Chat und
-- Reiter dieselben Zahlen zeigen. Neue Rang-Kacheln gehen vor; sonst zählt, ob das Tier „Tier studiert“
-- wurde; dann nennt sie die studierten Tiere der Zone, nicht den Zähler „Tiere“ des Reiters, der seit #176 schon
-- ab „Tier gefunden“ zählt. Ein Fund meldet sich nicht. Der Zonenname steht vorne, weil deutsche Zonen sonst je
-- einen eigenen Artikel bräuchten.
local function discoverState(npc, map)
  if not (map and ns.Discovering()) then return nil end
  local found = {}
  for _, e in ipairs(ns.ZoneProgress(map).rankList) do
    if e.found then found[e.r] = true end
  end
  return { status = ns.BeastStatus(npc, map), found = found }
end

local function announceDiscovery(npc, map, before)
  if not (before and ns.Discovering()) then return end
  local p = ns.ZoneProgress(map)
  local parts = {}
  for _, e in ipairs(p.rankList) do
    if e.found and not before.found[e.r] then
      local rank = ns.RankLabel(e.a, e.r)
      parts[#parts + 1] = ns.AbilityName(e.a) .. (rank ~= "" and (" " .. rank) or "")
    end
  end
  if #parts > 0 then
    ns.Print((L["Discovered: %s – %s: %d of %d ranks"]):format(table.concat(parts, ", "), ns.ZoneName(map),
      p.ranksFound, p.ranks))
  elseif before.status ~= "known" and ns.BeastStatus(npc, map) == "known" then
    -- die studierten Tiere (p.known), nicht X des Zählers „Tiere“: der zählt seit #176 ab „Tier gefunden“
    ns.Print((L["Discovered: %s studied – %s: %d of %d beasts studied"]):format(ns.BeastName(npc),
      ns.ZoneName(map), p.known, p.beasts))
  end
end

-- ---- Name zur NPC-ID vom Client (#231) ----
-- In einer Instanz ist der Name des Ziels geheim; ein dort gezähmtes Tier, das nicht in den Daten steht, hätte keinen.
-- Draußen nennt der Client den Namen zur NPC-ID, sobald er das Tier kennt (Probe vom 10.12.2026, api-befunde.md):
-- C_TooltipInfo.GetHyperlink("unit:Creature-0-0-0-0-<NPC-ID>-0000000000"), erste Zeile. Gefragt wird nur für eigene
-- Zähmungen und für Tiere, die ein Jagderfolg beim Namen nennt (#325), und nur ohne Namen in der Sprache des Clients,
-- außerhalb von Kampf und Instanz (dort geheim). Gespeichert kontoweit
-- in ForeverHunterPetsDB.names[npc][Sprache]; der Import nimmt ihn in die Stammdaten (tools/eigene/namen.json).
local NAME_LINK = "unit:Creature-0-0-0-0-%d-0000000000"
local function clientName(npc)
  if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return nil end
  local ok, d = pcall(C_TooltipInfo.GetHyperlink, NAME_LINK:format(npc))
  d = ok and ns.clean(d)
  local lines = type(d) == "table" and ns.clean(d.lines)
  local line = type(lines) == "table" and ns.clean(lines[1])
  local name = type(line) == "table" and ns.clean(line.leftText)
  if type(name) == "string" and name ~= "" then return name end
  return nil
end

-- Fragt für alle diese Tiere; liefert, wie viele Namen noch fehlen
local function resolveNames()
  if not ns.db or ns.Quiet() then return 0 end
  local lang = GetLocale and GetLocale() or "enUS"
  local added, missing = 0, 0
  local wanted = {}
  for npc, list in pairs(index()) do
    for _, o in ipairs(list) do if o.own then wanted[npc] = true break end end
  end
  if ns.FeatsOn() then
    for _, list in pairs(ns.ZONE_FEATS) do
      for _, z in ipairs(list) do if z.npc then wanted[z.npc] = true end end
    end
  end
  for npc in pairs(wanted) do
    if not ns.HasOwnName(npc) then
      local name = clientName(npc)
      if name then
        ns.db.names = ns.db.names or {}
        ns.db.names[npc] = ns.db.names[npc] or {}
        ns.db.names[npc][lang] = name
        added = added + 1
      else
        missing = missing + 1
      end
    end
  end
  -- Familie nachtragen für Tiere, die schon gezähmt sind (vor #231 nicht gemerkt): aus der Liste der eigenen Pets,
  -- Familien-ID oder Familienname in der Sprache des Clients
  local SI = C_StableInfo
  local okP, pets = false, nil
  if SI and SI.GetActivePetList then okP, pets = pcall(SI.GetActivePetList) end
  pets = okP and ns.clean(pets)
  for _, info in ipairs(type(pets) == "table" and pets or {}) do
    info = ns.clean(info)
    local npc = type(info) == "table" and tonumber(ns.clean(info.creatureID))
    if npc and not ns.BeastFamily(npc) then
      local own = false
      for _, o in ipairs(index()[npc] or {}) do if o.own then own = true break end end
      local fam = own and tonumber(ns.clean(info.familyID))
      local famName = own and not fam and ns.clean(info.familyName)
      if type(famName) == "string" and famName ~= "" then
        for id in pairs(ns.FamilyIds()) do
          if ns.FamilyName(id) == famName then fam = id break end
        end
      end
      if fam then
        ns.db.tameFams = ns.db.tameFams or {}
        ns.db.tameFams[npc] = fam
        added = added + 1
      end
    end
  end
  if added > 0 then ns.ObservationsChanged() end
  return missing
end
ns.ResolveNames = resolveNames

-- Nach dem Laden (auch beim Verlassen einer Instanz) und nach einer Zähmung; kennt der Client ein Tier noch nicht,
-- lädt ihn die erste Frage nach, deshalb ein zweiter Versuch
local function resolveSoon(delay)
  ns.After(delay, function()
    local missing = 0
    ns.SafeCall("names", function() missing = resolveNames() end)
    if missing > 0 then ns.After(10, function() ns.SafeCall("names", resolveNames) end) end
  end)
end
ns.On("PLAYER_ENTERING_WORLD", function() resolveSoon(5) end)

-- ---- NPC-ID vom eigenen Pet (#231) ----
-- In einer Instanz ist die GUID des Ziels in der Gruppe geheim (api-befunde.md). Die NPC-ID des gezähmten Tiers
-- nennt dann das neue Pet: C_StableInfo.GetActivePetList() → creatureID (Gegenprobe vom 10.12.2026: bei 7 Zähmungen
-- gleich der NPC-ID vom Ziel). Das neue Pet ist das, dessen petNumber beim Zauberbeginn noch nicht da war.
-- Liefert { [petNumber] = creatureID | false } oder nil, wenn der Client die Liste nicht nennt.
local function activePets()
  local SI = C_StableInfo
  if not (SI and SI.GetActivePetList) then return nil end
  local ok, list = pcall(SI.GetActivePetList)
  list = ok and ns.clean(list)
  if type(list) ~= "table" then return nil end
  local out = {}
  for _, info in ipairs(list) do
    info = ns.clean(info)
    local num = type(info) == "table" and tonumber(ns.clean(info.petNumber))
    if num then out[num] = tonumber(ns.clean(info.creatureID)) or false end
  end
  return out
end
ns.ActivePets = activePets   -- auch für Core/Upgrades.lua (#347)

-- creatureID des Pets, das seit before neu ist; nil, solange es keins gibt, und wenn es mehr als eins ist
local function newPetCreature(before)
  local now = activePets()
  if not (now and before) then return nil end
  local found
  for num, cid in pairs(now) do
    if before[num] == nil then
      if found ~= nil or not cid then return nil end
      found = cid
    end
  end
  return found
end

local function record()
  if not pending then return end
  local now = GetTime()
  if pending.stopped and now - pending.stopped > WAIT_STOP or not pending.stopped and now - pending.started > WAIT_START then
    pending = nil
    return
  end
  if not pending.stopped then return end
  local ok, exists = pcall(UnitExists, "pet")
  if not (ok and ns.clean(exists)) then return end
  local ids = petSpells()
  if not ids then return end
  -- in einer Instanz ohne lesbare NPC-ID am Ziel: vom neuen Pet (#231); bis es in der Liste steht, später noch einmal
  if not pending.npc then
    pending.npc = newPetCreature(pending.petsBefore)
    if not pending.npc then return end
  end
  local okL, level = pcall(UnitLevel, "pet")
  level = okL and tonumber(ns.clean(level)) or pending.level
  local okS, speed = pcall(UnitAttackSpeed, "pet")
  speed = okS and tonumber(ns.clean(speed))
  local p = pending
  pending = nil
  local before = discoverState(p.npc, p.seenMap)   -- vor Zelle, Zone und Zähmung (#51)
  -- Ein Tier mit Besitzer lässt sich nicht zähmen: Die Zähmung hebt einen eigenen Treffer am Tooltip
  -- (ForeverHunterPetsDB.owned) auf dieser Karte auf, bevor Zelle und Zone gespeichert werden (#124)
  local owned = p.map and ns.db.owned and ns.db.owned[p.npc]
  if type(owned) == "table" and type(owned.maps) == "table" then
    owned.maps[p.map] = nil
    if not next(owned.maps) then ns.db.owned[p.npc] = nil end
  end
  if p.map and ns.AddCells then ns.AddCells(p.npc, p.map, p.cell) end
  if p.seenMap and ns.NoteSeenIn then ns.NoteSeenIn(p.npc, p.seenMap) end
  if not (level and level > 0) then return end

  ns.db.obs = ns.db.obs or {}
  local function entry(spd)
    return ("%d;%d;%s;%s;%d;%s"):format(p.npc, level, table.concat(ids, ","), spd and ("%.1f"):format(spd) or "",
      p.time, ns.MyRep and ns.MyRep() or "")
  end
  p.time = time and time() or 0
  table.insert(ns.db.obs, entry(speed))
  -- Familie vom neuen Pet, falls das Tier keine hat (#231: in der Instanz ist sie am Ziel geheim, das Tier fehlt den Daten)
  if ns.PetFamily and not ns.BeastFamily(p.npc) then
    local fam = ns.PetFamily()
    if type(fam) == "number" then
      ns.db.tameFams = ns.db.tameFams or {}
      ns.db.tameFams[p.npc] = fam
    end
  end
  resolveSoon(2)   -- Name vom Client, falls das Tier keinen hat (#231); in der Instanz erst beim Verlassen
  -- Das Tempo ist beim ersten Lesen oft noch geheim (Zähm-Probe): kurz danach nachtragen
  if not speed then
    local slot = #ns.db.obs
    for _, d in ipairs({ 1, 3 }) do
      ns.After(d, function()
        if ns.db.obs[slot] ~= entry(nil) then return end
        local ok2, s = pcall(UnitAttackSpeed, "pet")
        s = ok2 and tonumber(ns.clean(s))
        if s and s > 0 then
          ns.db.obs[slot] = entry(s)
          ns.ObservationsChanged()
        end
      end)
    end
  end

  -- Chatzeile: was das Tier mitbrachte. Erst das Zauberbuch erheben: Ein Rang, den noch kein Pet hatte, ist
  -- sonst unbekannt (Junger Fleischreißer mit Demoralisierendem Kreischen, 16.10.2026). Fehlt einem Zauber
  -- der Rang, weil der Client seine Daten erst nachlädt (#17), wartet die Zeile, höchstens WAIT_RANK Sekunden;
  -- jeder Versuch liest das Zauberbuch neu. Danach steht ein noch unbekannter Zauber mit Namen, ohne Rang da.
  local tries = 0
  local function announce()
    tries = tries + 1
    if ns.SurveyPetSpells then ns.SafeCall("survey", ns.SurveyPetSpells, tries == 1) end
    ns.MergeSurveyAbilities()
    local late = tries * RETRY >= WAIT_RANK
    if not late and ns.SurveyRankPending and ns.SurveyRankPending(ids) then
      ns.After(RETRY, function() ns.SafeCall("observe", announce) end)
      return
    end
    -- Das Angriffstempo (#189) steht vorn wie im Tier-Tooltip: „Schnellerer Angriff VI (1,2 s)“ (#270)
    local idx, traits, parts, speeds = spellIndex(), traitIndex(), {}, {}
    for _, id in ipairs(ids) do
      local x = idx[id]
      local t = not x and traits[id]
      if x then
        local rank = ns.RankLabel(x.a, x.r)
        parts[#parts + 1] = ns.AbilityName(x.a) .. (rank ~= "" and (" " .. rank) or "")
      elseif t then
        speeds[#speeds + 1] = ns.AbilityName(t.a) .. " (" .. ns.Decimal(t.a.speed) .. " s)"
      elseif late and not knownSpell(id) then
        local e = ns.db.survey and ns.db.survey.spells and ns.db.survey.spells[id]
        if e and e.name and not e.passive then parts[#parts + 1] = e.name end
      end
    end
    table.sort(parts)
    table.sort(speeds)
    for i, s in ipairs(speeds) do table.insert(parts, i, s) end
    ns.Print((L["Observed: %s (level %d) brought %s"]):format(ns.BeastName(p.npc),
      level, #parts > 0 and table.concat(parts, ", ") or L["no ability"]))
    ns.ObservationsChanged()
    announceDiscovery(p.npc, p.seenMap, before)
  end
  ns.ObservationsChanged()
  announce()
  if ns.FeatsTouched then ns.FeatsTouched() end   -- Jagderfolge (#184)
  -- teilen, wenn das Tempo nachgetragen sein kann (Core/Comm.lua)
  local slot = #ns.db.obs
  ns.After(4, function()
    if ns.ShareOwn then ns.SafeCall("share", ns.ShareOwn, ns.db.obs[slot]) end
  end)
end

ns.On("UNIT_SPELLCAST_CHANNEL_START", function(unit, _, spellID)
  if ns.clean(unit) ~= "player" or ns.clean(spellID) ~= TAME_BEAST then return end
  local okG, guid = pcall(UnitGUID, "target")
  local npc = okG and npcFromGuid(guid) or nil
  -- In einer Instanz (#231) kommt der Ort immer aus der Instanz, allein wie in der Gruppe; ist die NPC-ID am Ziel
  -- geheim, nennt sie nach dem Zähmen das neue Pet (record). Lesbar geht sie vor.
  local instZone, instCell
  if ns.InstanceHere then instZone, instCell = ns.InstanceHere() end
  if not npc and not instZone then pending = nil; return end
  local okL, level = pcall(UnitLevel, "target")
  pending = { npc = npc, level = okL and tonumber(ns.clean(level)) or nil, started = GetTime() }
  if instZone then
    pending.map, pending.cell, pending.seenMap = instZone, instCell, instZone
    pending.petsBefore = activePets()
    if not (npc or pending.petsBefore) then pending = nil end   -- ohne Pet-Liste ließe sich das Tier nicht bestimmen
    return
  end
  -- Fundort beim Zauberbeginn, solange das Tier noch steht; gespeichert wird er erst, wenn das Zähmen gelingt.
  -- Immer, nicht erst aus 10 m (Core/Places.lua): „Wildtier zähmen“ reicht nur etwa 30 m, die Zelle des
  -- Spielers (60–100 m) zeigt also die Gegend des Tiers. Vorher fehlte Tieren, die man aus der Ferne zähmte,
  -- der Fundort (Junger Fleischreißer, 16.10.2026).
  pending.map, pending.cell = ns.CellHere()
  -- die Zone für seenIn (Core/Discover.lua) unabhängig von der Entfernung
  pending.seenMap = ns.CellHere and (ns.CellHere())
end)

ns.On("UNIT_SPELLCAST_CHANNEL_STOP", function(unit, _, spellID)
  if pending and ns.clean(unit) == "player" and ns.clean(spellID) == TAME_BEAST then pending.stopped = GetTime() end
end)

local function cancel(unit, _, spellID)
  if pending and ns.clean(unit) == "player" and ns.clean(spellID) == TAME_BEAST then pending = nil end
end
ns.On("UNIT_SPELLCAST_INTERRUPTED", cancel)
ns.On("UNIT_SPELLCAST_FAILED", cancel)

ns.On("UNIT_PET", function(unit)
  if not pending or ns.clean(unit) ~= "player" then return end
  ns.SafeCall("observe", record)
  -- falls das Zauberbuch noch fehlt: kurz danach noch einmal
  ns.After(1, function() ns.SafeCall("observe", record) end)
end)
ns.On("SPELLS_CHANGED", function()
  if pending then ns.SafeCall("observe", record) end
end)

-- ---- Wildtierkunde (#183) ----
-- Der zweite Weg zu „Tier studiert“, gleichwertig mit dem Zähmen. Wildtierkunde zeigt in Forever keine Fähigkeiten,
-- auch nicht verborgen (Probe vom 16.12.2026, api-befunde.md); was das Tier lehrt, kommt aus den kompletten Daten (#169).
-- Erkannt am erfolgreichen Zauber; Beleg ist die Aura 1462 vom Spieler auf dem Ziel, damit nur das Tier zählt, auf das
-- sie wirklich gewirkt wurde. Steht sie nicht sofort da, wird kurz danach noch einmal nachgesehen. Nur draußen und ohne
-- Kampf (ns.Quiet): In Instanzen ist die NPC-ID am Ziel geheim, und anders als beim Zähmen nennt sie kein neues Pet.
-- Nur wilde Tiere wie bei der Sichtung (ns.WildBeast, ns.Excluded). Gespeichert wird lore[npc] = true, lokal, nicht
-- geteilt, wie die eigenen Zellen je Charakter (ForeverHunterPetsCharDB) und fürs Konto (ForeverHunterPetsDB);
-- gelesen über ns.Finds() in ns.Studied. Dazu wie beim Zähmen die Zelle des Spielers und seenIn: Wildtierkunde reicht
-- 40 m, das Zähmen 30 m, bei Zellen von 60–100 m macht das wenig aus, und ohne Zelle hieße das Tier nicht „gefunden“.
-- Dazu merkt sich und teilt das Addon, ob der Tooltip „Zähmbar“ oder „Nicht zähmbar“ zeigt (#306, Core/Tameable.lua),
-- auch bei Tieren der Sperrliste und nicht angreifbaren, die sonst nichts zählen. Ein nicht zähmbares Tier wird nicht
-- studiert; sonst riefe die Rückmeldung dazu auf, es zu zähmen.
local LORE_RETRY = { 0.3, 1 }   -- Sekunden nach dem Zauber, wenn die Aura noch fehlt

local function loreName()
  if C_Spell and C_Spell.GetSpellName then
    local ok, v = pcall(C_Spell.GetSpellName, ns.BEAST_LORE)
    v = ok and ns.clean(v) or nil
    if type(v) == "string" and v ~= "" then return v end
  end
  return L["Beast Lore"]
end
ns.BeastLoreName = loreName

-- Ist die Einheit der Spieler selbst? In einer Gruppe nennt der Client ihn womöglich als „party…“ oder „raid…“.
local function isMe(unit)
  unit = ns.clean(unit)
  if unit == "player" then return true end
  if type(unit) ~= "string" or not UnitIsUnit then return false end
  local ok, same = pcall(UnitIsUnit, unit, "player")
  return ok and ns.clean(same) == true
end

-- Trägt das Ziel Wildtierkunde vom Spieler? Geheimes gilt als nein. Gesucht wird unter den schädlichen und den
-- hilfreichen Auren: Bei einem freundlichen Tier (Reittier beim Reitlehrer) steht sie unter den hilfreichen (#306, im
-- Spiel geprüft).
local function loreAura(unit)
  local UA = C_UnitAuras
  if not (UA and UA.GetAuraDataByIndex) then return false end
  for _, filter in ipairs({ "HARMFUL", "HELPFUL" }) do
    for i = 1, 40 do
      local ok, a = pcall(UA.GetAuraDataByIndex, unit, i, filter)
      a = ok and ns.clean(a)
      if type(a) ~= "table" then break end
      if ns.clean(a.spellId) == ns.BEAST_LORE and isMe(a.sourceUnit) then return true end
    end
  end
  return false
end

-- Studiert über Wildtierkunde: speichern, Zelle, Rückmeldung (einmal je Tier und Charakter, nur im Entdeckermodus)
function ns.StudyByLore(npc, map, cell)
  if not (ns.db and npc) then return end
  local before = discoverState(npc, map)
  local was = ns.Studied(npc)
  if map and cell and ns.AddCells then ns.AddCells(npc, map, cell) end
  if map and ns.NoteSeenIn then ns.NoteSeenIn(npc, map) end
  ns.db.lore = ns.db.lore or {}
  ns.db.lore[npc] = true
  if ns.char then
    ns.char.lore = ns.char.lore or {}
    ns.char.lore[npc] = true
  end
  ns.ObservationsChanged()
  if was or not ns.Discovering() then return end
  if ns.FeatsTouched then ns.FeatsTouched() end   -- Jagderfolge (#184)
  local info, unsure = ns.TeachInfo(npc, true)
  local text
  if info then
    text = L["%s: %s studied – now you know what it teaches you."]
  elseif unsure then
    text = L["%s: %s studied – but hunters need more proof of what it teaches. Tame it!"]
  else
    text = L["%s: %s studied – but no hunter knows yet what it teaches. Tame it!"]
  end
  ns.Print(text:format(loreName(), ns.BeastName(npc)))
  if map then announceDiscovery(npc, map, before) end
end

ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
  if ns.clean(unit) ~= "player" or ns.clean(spellID) ~= ns.BEAST_LORE then return end
  if ns.Quiet() or (ns.Possessing and ns.Possessing()) then return end
  if not ns.WildBeast("target") then return end
  local okG, guid = pcall(UnitGUID, "target")
  guid = okG and ns.clean(guid)
  local npc = guid and npcFromGuid(guid)
  if not npc then return end
  local excluded = ns.Excluded("target", npc, guid)            -- merkt sich Begleiter von NPCs
  if excluded and ns.HasOwner("target", guid) then return end   -- bei ihnen gilt auch die Zeile „Zähmbar“ nicht
  local map, cell
  if ns.CellHere then map, cell = ns.CellHere() end
  local tries = 0
  local function check()
    tries = tries + 1
    if ns.Quiet() then return end
    local okT, now = pcall(UnitGUID, "target")
    if not okT or ns.clean(now) ~= guid then return end   -- anderes Ziel: lieber nichts
    if loreAura("target") then
      -- Spezialisierung und Ernährung der Familie aus dem Tooltip des Ziels (#292, Core/Trophies.lua); vor dem
      -- Studieren, denn das zeichnet die Reiter sofort neu, sonst bliebe „Ernährung: unbekannt“ stehen. Fehlen die
      -- Zeilen noch (der Tooltip kommt womöglich nach der Aura), wird kurz danach noch einmal gelesen und dann neu
      -- gezeichnet, nur solange dasselbe Tier im Ziel ist.
      local fam = ns.WildBeast("target") or ns.BeastFamily(npc)
      local got = excluded or ns.NoteFamilyLore("target", fam)
      local tameable = ns.NoteTameable("target", npc, guid)
      if not excluded and tameable ~= false then ns.StudyByLore(npc, map, cell) end
      if not got or tameable == nil then
        for _, delay in ipairs(LORE_RETRY) do
          ns.After(delay, function() ns.SafeCall("lore", function()
            if got and tameable ~= nil or ns.Quiet() then return end
            local okN, cur = pcall(UnitGUID, "target")
            if not okN or ns.clean(cur) ~= guid then return end
            if tameable == nil then tameable = ns.NoteTameable("target", npc, guid) end
            if got then return end
            got = ns.NoteFamilyLore("target", fam)
            if got and ns.ShowConfChanged then ns.ShowConfChanged() end
          end) end)
        end
      end
    elseif LORE_RETRY[tries] then
      ns.After(LORE_RETRY[tries], function() ns.SafeCall("lore", check) end)
    end
  end
  check()
end)
