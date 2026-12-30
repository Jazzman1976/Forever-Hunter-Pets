-- Forever Hunter Pets · Lesungen der Wildtierausbildung teilen (#111). Fremde Ränge (#103) kommen ohne Pet-Stufe und
-- TP herein; die zeigt nur die Wildtierausbildung. Aus jeder bestätigten eigenen Lesung (Core/Survey.lua: zwei
-- Öffnungen nacheinander mit derselben Liste) entsteht je Fähigkeit ein Stück: alle Ränge einer Fähigkeit aus dieser
-- Lesung, mit Status, angezeigten TP und Pet-Stufe. Die TP-Rechnung braucht nur Zeilen derselben Fähigkeit aus
-- derselben Lesung (#210), deshalb genügt ein Stück je Fähigkeit.
--
-- Ein Stück wird gesendet und angenommen nur, wenn (ns.CheckReading, für Sender und Empfänger dieselbe Prüfung) jeder
-- Rang darin ein lernbarer Rang der Daten ist (auch fremde Ränge aus Zähmungen; keine Jägerzauber, kein Tempo) und alle
-- zu einer Fähigkeit gehören. Der Vergleich mit den Daten verwirft nichts, er ordnet nur ein (#328):
--   dev    TP oder Pet-Stufe anders als in den Daten: Im Spiel hat sich etwas geändert, oder eine Angabe ist falsch
--   new    füllt eine Lücke (ein Rang ohne TP oder Pet-Stufe) oder zeigt eine Familie, die die Daten nicht kennen
--   known  alles bekannt; wird nicht gesendet und fällt bei vollem Speicher zuerst weg
-- TP und Pet-Stufe gelten erst in den Stammdaten, nach der Melder-Regel (tools/build-data.mjs); im Spiel ändert ein
-- fremdes Stück daran nichts. Zwei Dinge zeigt das Addon schon vorher: eine neue Familie (ns.ForeignFamilies) und dass
-- eine Ausnahme vom Normalpreis nicht mehr stimmt (ns.PriceRefuted, #333).
--
-- Ablage ForeverHunterPetsDB.readings: Zeichenketten „familie;zeilen;zeit;melder“, zeilen = „id:s:tp:stufe,…“ mit
-- s = u (gelernt), a (verfügbar), n (nicht verfügbar). Je Melder, Familie und Fähigkeit nur das neueste Stück,
-- höchstens MAX_STORED; ist es voll, fällt das älteste fremde bekannte weg, sonst das älteste fremde. Nachricht: „L1;“ davor (Core/Comm.lua).
local _, ns = ...

-- Bis #254: höchstens 500 Stücke (war voll) und 100 TP (verwarf echte Lesungen der höchsten Ränge, etwa Große
-- Ausdauer R9 mit 150 TP). 300 TP hat ein Pet der Stufe 60 höchstens insgesamt; mehr kann kein Rang kosten.
local MAX_RANKS, MAX_STORED, MAX_TP, MAX_LEVEL = 12, 2000, 300, 63
local MIN_TIME = 1788220800   -- 01.09.2026, wie in Core/Comm.lua
local CODE = { used = "u", available = "a", unavailable = "n" }

local function abilityKey(a) return tostring(a.en or a.de or (a.ranks[1] and a.ranks[1].id)) end

-- Prüft ein Stück einer Familie: rows = { { id, s, tp, lvl }, … }. Liefert die Fähigkeit, die Einordnung („dev“, „new“,
-- „known“) und ob eine Pet-Stufe abweicht, sonst nil und den Grund.
-- Aktueller Rang ist der höchste gelernte; darunter zeigt die Liste den vollen Preis, darüber den Aufpreis.
-- petRank (nur beim eigenen Pet): Einen mitgebrachten Rang zeigt die Liste nicht immer als gelernt, sondern mit 0 TP
-- (#4); dann ist er der aktuelle, und eine 0 darunter ist kein Preis.
-- Verglichen wird mit dem Preis dieser Familie laut Stammdaten (ns.DataPrice, #333).
function ns.CheckReading(fam, rows, petRank)
  if #rows == 0 or #rows > MAX_RANKS then return nil, "Größe" end
  local a
  for _, x in ipairs(rows) do
    local hit = ns.RankById(x.id)
    if not hit then return nil, "unbekannter Rang" end
    if a and hit.a ~= a then return nil, "mehrere Fähigkeiten" end
    a = hit.a
  end
  local cur
  for _, x in ipairs(rows) do
    local r = ns.RankById(x.id).r
    if x.s == "u" and (not cur or r.rank > cur.rank) then cur = r end
  end
  if petRank then
    for _, r in ipairs(a.ranks) do
      if r.rank == petRank and (not cur or r.rank > cur.rank) then cur = r end
    end
  end
  local dev, badLevel, new = false, false, not ns.DataFamily(a, fam)
  for _, x in ipairs(rows) do
    local r = ns.RankById(x.id).r
    if r.tp == nil or r.level == nil then new = true end
    if r.level ~= nil and x.lvl ~= r.level then dev, badLevel = true, true end
    local price = ns.DataPrice(r, fam)
    if price ~= nil then
      local full
      if not cur or r.rank < cur.rank then
        if not (petRank and cur and x.tp == 0) then full = x.tp end
      elseif r.rank > cur.rank and ns.DataPrice(cur, fam) ~= nil then
        full = x.tp + ns.DataPrice(cur, fam)
      end
      if full ~= nil and full ~= price then dev = true end
    end
  end
  return a, dev and "dev" or new and "new" or "known", badLevel
end

local function encode(rows)
  local parts = {}
  for _, x in ipairs(rows) do parts[#parts + 1] = ("%d:%s:%d:%d"):format(x.id, x.s, x.tp, x.lvl) end
  return table.concat(parts, ",")
end

-- „familie;zeilen;zeit;melder[;…]“ lesen; Felder am Ende, die diese Version nicht kennt, werden übergangen (#12)
function ns.ParseReading(s)
  if type(s) ~= "string" then return nil end
  local fam, list, t, rep, rest = s:match("^(%d+);([%d:%a,]+);(%d+);(%x+)(.*)$")
  fam, t = tonumber(fam), tonumber(t)
  if not (fam and list and t and rep) or (rest ~= "" and rest:sub(1, 1) ~= ";") then return nil end
  local rows = {}
  for item in list:gmatch("[^,]+") do
    local id, code, tp, lvl = item:match("^(%d+):([uan]):(%d+):(%d+)$")
    id, tp, lvl = tonumber(id), tonumber(tp), tonumber(lvl)
    if not (id and code and tp and lvl) then return nil end
    rows[#rows + 1] = { id = id, s = code, tp = tp, lvl = lvl }
    if #rows > MAX_RANKS then return nil end
  end
  local mine = ns.db and ns.db.myReps
  return { fam = fam, rows = rows, time = t, rep = rep, own = (mine and mine[rep]) and true or false }
end

-- Form: Familie, Zauber, Status, TP, Stufe, Zeit, Melder. Liefert das Stück oder nil und den Grund.
local function plausible(s)
  local o = ns.ParseReading(s)
  if not o then return nil, "unlesbar" end
  if #o.rep ~= 8 then return nil, "Melder" end
  if o.fam < 1 or o.fam > 1000 or (ns.DEMON_FAMILY and ns.DEMON_FAMILY[o.fam]) then return nil, "Familie" end
  for _, x in ipairs(o.rows) do
    if x.id < 1 or x.id > 9999999 or x.tp > MAX_TP or x.lvl < 1 or x.lvl > MAX_LEVEL then return nil, "Werte" end
  end
  local now = time and time() or 0
  if o.time < MIN_TIME or (now > 0 and o.time > now + 86400) then return nil, "Zeit unplausibel" end
  return o
end

local function store()
  if not ns.db then return nil end
  if type(ns.db.readings) ~= "table" then ns.db.readings = {} end
  return ns.db.readings
end

-- Einordnung eines abgelegten Stücks, gemerkt je Zeichenkette: Bei bis zu 2000 Stücken wäre jeder Gruß sonst ein
-- Durchlauf mit 2000 Prüfungen. Neue Ränge oder Fähigkeiten ändern die Einordnung, dann beginnt es von vorn.
local classOf = {}
local function classify(s)
  local c = classOf[s]
  if c == nil then
    local o = ns.ParseReading(s)
    local a, class = nil, nil
    if o then a, class = ns.CheckReading(o.fam, o.rows) end
    c = a and class or "none"   -- unlesbar, oder die Daten kennen den Rang nicht mehr
    classOf[s] = c
  end
  return c
end

-- ---- Neue Familien aus fremden Lesungen (#328) ----
-- [Fähigkeit] = { [Familie] = { [Melder] = true } }, nur Familien, die nicht in den Stammdaten stehen. Ein Stück mit
-- abweichender Pet-Stufe zählt nicht. Ob es reicht, entscheidet ns.FamilyConf (Core/Index.lua).
local famIndex
local priceIndex   -- siehe „Widerlegte Ausnahmen“ unten
ns.OnAbilitiesChanged(function() classOf, famIndex, priceIndex = {}, nil, nil end)

local NONE = {}
function ns.ForeignFamilies(a)
  if not famIndex then
    famIndex = {}
    for _, s in ipairs((ns.db and type(ns.db.readings) == "table" and ns.db.readings) or {}) do
      -- erst nur Familie und erster Rang: Fast alle Stücke haben eine bekannte Familie und müssen nicht zerlegt werden
      local fam, id = nil, nil
      if type(s) == "string" then fam, id = s:match("^(%d+);(%d+):") end
      fam = tonumber(fam)
      local hit = fam and ns.RankById(tonumber(id))
      if hit and not ns.DataFamily(hit.a, fam) then
        local o = ns.ParseReading(s)
        if o and not o.own then
          local ab, _, badLevel = ns.CheckReading(fam, o.rows)
          if ab and not badLevel then
            local fams = famIndex[ab] or {}
            famIndex[ab] = fams
            fams[fam] = fams[fam] or {}
            fams[fam][o.rep] = true
          end
        end
      end
    end
  end
  return famIndex[a] or NONE
end

-- ---- Widerlegte Ausnahmen vom Normalpreis (#333) ----
-- Zeigt eine neuere Lesung einer Familie wieder den Normalpreis, stimmt ihre Ausnahme nicht mehr: eine eigene sofort,
-- fremde ab der üblichen Schwelle. Nur genau dieser Wert zählt: Eine 0 kann ein mitgebrachter Rang sein, ein kleiner
-- Preis ein Aufpreis. Der Normalpreis ist der höchste, als Aufpreis kann er also nur dastehen, wenn der volle Preis
-- mindestens so hoch ist – die Ausnahme ist dann in jedem Fall falsch.
-- [Zauber-ID] = { [Familie] = { own = true oder nil, n = Zahl, reps = { [Melder] = true } } }
local function withException(o)
  for _, x in ipairs(o.rows) do
    local hit = ns.RankById(x.id)
    if hit and hit.r.tpFam and hit.r.tpFam[o.fam] then return true end
  end
  return false
end

local function buildPriceIndex()
  priceIndex = {}
  local fams = {}   -- nur Stücke dieser Familien müssen zerlegt werden
  for _, a in ipairs(ns.Data.abilities) do
    for _, r in ipairs(a.ranks) do
      for f in pairs(r.tpFam or NONE) do fams[f] = true end
    end
  end
  if not next(fams) then return end
  for _, s in ipairs((ns.db and type(ns.db.readings) == "table" and ns.db.readings) or {}) do
    local fam = type(s) == "string" and tonumber(s:match("^(%d+);"))
    local o = fam and fams[fam] and ns.ParseReading(s)
    for _, x in ipairs(o and o.rows or NONE) do
      local hit = ns.RankById(x.id)
      local r = hit and hit.r
      local own = r and r.tpFam and r.tpFam[fam]
      if own and x.tp == r.tp and o.time > own[2] then
        priceIndex[x.id] = priceIndex[x.id] or {}
        local e = priceIndex[x.id][fam] or { n = 0, reps = {} }
        priceIndex[x.id][fam] = e
        if o.own then
          e.own = true
        elseif not e.reps[o.rep] then
          e.reps[o.rep] = true
          e.n = e.n + 1
        end
      end
    end
  end
end

function ns.PriceRefuted(r, fam)
  if not priceIndex then buildPriceIndex() end
  local e = priceIndex[r.id] and priceIndex[r.id][fam]
  if not e then return false end
  return e.own == true or ns.ForeignConf(e.reps, e.n) == ns.CONF_SURE
end

-- Ansichten nachziehen, wenn Stücke eine neue Familie oder etwas zu einer Ausnahme zeigen: gesammelt, höchstens alle 5 s
local refreshPending = false
local function viewsChanged()
  famIndex, priceIndex = nil, nil
  if refreshPending then return end
  refreshPending = true
  ns.After(5, function()
    refreshPending = false
    ns.ShowConfChanged()
  end)
end

-- Ablegen: je Melder, Familie und Fähigkeit nur das neueste. Liefert true (neu), false (schon bekannt oder älter).
-- Zerlegt wird nur, was das Kürzel des Melders enthält (#254): Bei bis zu 2000 Stücken wäre sonst jede empfangene
-- Nachricht ein Durchlauf mit 2000 ParseReading. Ein zufälliger Treffer (etwa in der Zeit) fällt beim Zerlegen raus.
local function keep(o, a, s)
  local list = store()
  if not list then return false end
  local key = abilityKey(a)
  local mark = ";" .. o.rep
  for i = #list, 1, -1 do
    local old = type(list[i]) == "string" and list[i]:find(mark, 1, true) and ns.ParseReading(list[i])
    local hit = old and old.rep == o.rep and old.fam == o.fam and old.rows[1] and ns.RankById(old.rows[1].id)
    if hit and abilityKey(hit.a) == key then
      if list[i] == s or old.time >= o.time then return false end
      classOf[list[i]] = nil
      table.remove(list, i)
    end
  end
  if #list >= MAX_STORED then
    -- zuerst das älteste fremde, das nur Bekanntes zeigt, sonst das älteste fremde (#328)
    local mine, drop = ns.db.myReps or {}, nil
    for i = 1, #list do
      local rep = type(list[i]) == "string" and list[i]:match("^%d+;[^;]*;%d+;(%x+)")
      if not (rep and mine[rep]) then
        drop = drop or i
        local class = rep and classify(list[i]) or "none"
        if class == "known" or class == "none" then drop = i; break end
      end
    end
    if not drop then return false end
    classOf[list[drop]] = nil
    table.remove(list, drop)
    famIndex, priceIndex = nil, nil
  end
  list[#list + 1] = s
  if (not o.own and not ns.DataFamily(a, o.fam)) or withException(o) then viewsChanged() end
  return true
end

-- Empfang (Core/Comm.lua): Liefert neu gespeichert?, sonst den Grund, und das Kürzel des Melders, sobald gültig.
function ns.ReceiveReading(s)
  local o, why = plausible(s)
  if not o then return false, why end
  local myRep = ns.MyRep and ns.MyRep()
  if o.own or o.rep == myRep then return false, "eigene" end
  local a, why2 = ns.CheckReading(o.fam, o.rows)
  if not a then return false, why2, o.rep end
  if not keep(o, a, s) then return false, "schon bekannt", o.rep end
  return true, nil, o.rep
end

-- Eine bestätigte eigene Lesung (Core/Survey.lua): je Fähigkeit ein Stück, geprüft, nur mit Abweichung oder Neuem;
-- ablegen und einmal je Sitzung über Gilde und Gruppe senden. Eine Abweichung, die nur ein mitgebrachter Rang des Pets
-- vortäuscht, zählt nicht.
local sentThisSession = {}
function ns.ReadingConfirmed(fam, reading)
  local rep = ns.MyRep and ns.MyRep()
  if not (rep and type(reading) == "table" and type(reading.rows) == "table") then return end
  local groups = {}
  for id, r in pairs(reading.rows) do
    local hit = ns.RankById(id)
    local code = CODE[r.status]
    if hit and code and type(r.cost) == "number" and type(r.level) == "number" then
      local key = abilityKey(hit.a)
      groups[key] = groups[key] or {}
      local g = groups[key]
      g[#g + 1] = { id = id, s = code, tp = r.cost, lvl = r.level, rank = hit.r.rank }
    end
  end
  local petRanks = ns.PetRanks and ns.PetFamily and ns.PetFamily() == fam and ns.PetRanks() or nil
  for _, rows in pairs(groups) do
    table.sort(rows, function(x, y) return x.rank < y.rank end)
    local a, class = ns.CheckReading(fam, rows)
    if class == "dev" and petRanks and petRanks[a] and ns.DataFamily(a, fam) then
      local _, real = ns.CheckReading(fam, rows, petRanks[a])
      if real ~= "dev" then class = "known" end
    end
    if a and class ~= "known" then
      local s = ("%d;%s;%d;%s"):format(fam, encode(rows), reading.at or 0, rep)
      local o = ns.ParseReading(s)
      if o and keep(o, a, s) and not sentThisSession[s] then
        sentThisSession[s] = true
        if ns.ShareReading then ns.ShareReading(s) end
      end
    end
  end
end

-- Für die Antwort auf einen Gruß: zwei Listen, Abweichungen und Neues (#328); darin eigene zuerst, dann fremde, jeweils
-- zufällig gemischt (#235); nichts vom Grüßenden. Bekanntes fehlt. Die Plätze vergibt Core/Comm.lua.
function ns.ReadingsToShare(theirs)
  local groups = { dev = { own = {}, other = {} }, new = { own = {}, other = {} } }
  for _, s in ipairs((ns.db and ns.db.readings) or {}) do
    local g = type(s) == "string" and groups[classify(s)]
    local o = g and ns.ParseReading(s)
    if o and o.own then g.own[#g.own + 1] = s elseif o and o.rep ~= theirs then g.other[#g.other + 1] = s end
  end
  local function join(g)
    local out = ns.Shuffle(g.own)
    for _, s in ipairs(ns.Shuffle(g.other)) do out[#out + 1] = s end
    return out
  end
  return join(groups.dev), join(groups.new)
end

-- Für /fhp teilen und die Herkunft (pruneVia): Zahl der fremden Stücke und ihre Melder
function ns.ForeignReadings()
  local n, reps = 0, {}
  for _, s in ipairs((ns.db and ns.db.readings) or {}) do
    local o = ns.ParseReading(s)
    if o and not o.own then n = n + 1; reps[o.rep] = true end
  end
  return n, reps
end
