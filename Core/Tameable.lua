-- Forever Hunter Pets · Zähmbarkeit aus Wildtierkunde (#306). Nach Wildtierkunde (1462) steht im Tooltip des Tiers
-- „Zähmbar“ oder „Nicht zähmbar“, die Client-Texte TAMEABLE und NOT_TAMEABLE. Das Addon merkt sich die Antwort je Tier
-- und teilt sie, auch bei Tieren, die schon in den Stammdaten stehen: So werden die Daten bestätigt, und es fällt auf,
-- wenn Blizzard etwas ändert (Maintainer, 24.12.2026). Im Spiel ändert eine fremde Angabe nichts; ausgewertet wird
-- beim Import (tools/build-data.mjs), entscheiden tut der Maintainer.
--
-- Die Zeile gilt nur für Tiere ohne Besitzer: Pets anderer Jäger und Begleiter von NPCs zeigen auch „Zähmbar“, Druiden
-- in Tiergestalt „Nicht zähmbar“ (api-befunde.md). Spieler und Pets scheiden vorher über ns.WildBeast aus.
--
-- Ablage ForeverHunterPetsDB.tameable: Zeichenketten „npc;1|0;zeit;melder“ (1 zähmbar), je Tier und Melder nur die
-- neueste. Nachricht: „B1;“ davor (Core/Comm.lua).
local _, ns = ...
local D = ns.Data

local MAX_STORED = 2000
local DROP = MAX_STORED / 20       -- so viele fallen auf einmal weg, wenn es voll ist
local FRESH = 30 * 86400           -- so lange gilt eine Angabe als frisch
local MIN_TIME = 1788220800        -- 01.09.2026, wie in Core/Comm.lua

local function clock() return time and time() or 0 end

-- „npc;1|0;zeit;melder[;…]“ lesen; Felder am Ende, die diese Version nicht kennt, werden übergangen (#12)
function ns.ParseTameable(s)
  if type(s) ~= "string" then return nil end
  local npc, yes, t, rep, rest = s:match("^(%d+);([01]);(%d+);(%x+)(.*)$")
  if not npc or (rest ~= "" and rest:sub(1, 1) ~= ";") then return nil end
  local mine = ns.db and ns.db.myReps
  return { npc = tonumber(npc), yes = yes == "1", time = tonumber(t), rep = rep, own = (mine and mine[rep]) and true or false }
end

-- Was sagt die Angabe gegenüber den Stammdaten? „dev“ Widerspruch, „open“ noch offen, „sure“ Bestätigung
function ns.TameableClass(o)
  if ns.BlockedSighting(o.npc) then return o.yes and "dev" or "sure" end
  local b = D.beasts[o.npc]
  if not b then return "open" end
  if not o.yes then return "dev" end
  return b.open and "open" or "sure"
end

local function store()
  if not ns.db then return nil end
  if type(ns.db.tameable) ~= "table" then ns.db.tameable = {} end
  return ns.db.tameable
end

-- Voll: fremde Angaben verdrängen, zuerst die ältesten Bestätigungen; eigene bleiben. Liefert, ob Platz wurde.
local function makeRoom(list)
  local foreign = {}
  for i, s in ipairs(list) do
    local o = ns.ParseTameable(s)
    if o and not o.own then foreign[#foreign + 1] = { i = i, sure = ns.TameableClass(o) == "sure", t = o.time } end
  end
  table.sort(foreign, function(x, y)
    if x.sure ~= y.sure then return x.sure end
    if x.t ~= y.t then return x.t < y.t end
    return x.i < y.i
  end)
  local gone = {}
  for k = 1, math.min(DROP, #foreign) do gone[foreign[k].i] = true end
  local kept = {}
  for i, s in ipairs(list) do if not gone[i] then kept[#kept + 1] = s end end
  for i = 1, #list do list[i] = kept[i] end
  return #foreign > 0
end

-- Angabe desselben Melders zu demselben Tier: Stelle und Eintrag, sonst nil. Zerlegt wird nur, was mit der NPC beginnt.
local function find(list, npc, rep)
  local mark = npc .. ";"
  for i, s in ipairs(list) do
    local o = type(s) == "string" and s:sub(1, #mark) == mark and ns.ParseTameable(s)
    if o and o.rep == rep then return i, o end
  end
end

-- ---- Lesen und merken ----
-- Farb- und Bildcodes entfernt ns.PlainTooltip (Core/Trophies.lua). Verglichen wird die ganze Zeile, denn „Nicht
-- zähmbar“ enthält „zähmbar“; fehlt ein Client-Text, wird nichts gemerkt.
local function readLine(unit)
  if not (C_TooltipInfo and C_TooltipInfo.GetUnit) then return nil end
  local yes, no = ns.clean(TAMEABLE), ns.clean(NOT_TAMEABLE)
  if type(yes) ~= "string" or type(no) ~= "string" or yes == no then return nil end
  local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
  data = ok and ns.clean(data)
  local lines = type(data) == "table" and ns.clean(data.lines)
  if type(lines) ~= "table" then return nil end
  for i, line in ipairs(lines) do
    local text = i > 1 and type(line) == "table" and ns.clean(line.leftText)   -- die erste Zeile ist der Name
    if type(text) == "string" then
      text = ns.PlainTooltip(text)
      if text == no then return false end
      if text == yes then return true end
    end
  end
  return nil
end

-- Nach Wildtierkunde (Core/Observe.lua): Antwort lesen, merken und teilen. Liefert true, false oder nil (keine Zeile,
-- Besitzer, Kampf). Erneuert wird die eigene Angabe nur bei anderer Antwort oder nach FRESH.
function ns.NoteTameable(unit, npc, guid)
  if not npc or ns.Quiet() or ns.HasOwner(unit, guid) then return nil end
  local yes = readLine(unit)
  if yes == nil then return nil end
  local list, rep = store(), ns.MyRep and ns.MyRep()
  if not (list and rep) then return yes end
  local now = clock()
  local i, old = find(list, npc, rep)
  if old and old.yes == yes and now - old.time < FRESH then return yes end
  if i then table.remove(list, i) end
  if #list >= MAX_STORED then makeRoom(list) end
  local s = ("%d;%d;%d;%s"):format(npc, yes and 1 or 0, now, rep)
  list[#list + 1] = s
  if ns.ShareTameable then ns.ShareTameable(s) end
  return yes
end

-- ---- Teilen (Core/Comm.lua) ----
-- Empfang: neu gespeichert?, sonst den Grund, und das Kürzel des Melders, sobald die Angabe gültig ist
function ns.ReceiveTameable(s)
  local o = ns.ParseTameable(s)
  if not o then return false, "unlesbar" end
  if o.own or o.rep == (ns.MyRep and ns.MyRep()) then return false, "eigene" end
  if #o.rep ~= 8 then return false, "Melder" end
  if o.npc < 1 or o.npc > 9999999 then return false, "Stufe oder NPC" end
  local now = clock()
  if o.time < MIN_TIME or (now > 0 and o.time > now + 86400) then return false, "Zeit unplausibel" end
  local list = store()
  if not list then return false, "Speicher voll" end
  local i, old = find(list, o.npc, o.rep)
  if old and old.time >= o.time then return false, "schon bekannt", o.rep end
  if i then table.remove(list, i) end
  if #list >= MAX_STORED and not makeRoom(list) then return false, "Speicher voll" end
  list[#list + 1] = ("%d;%d;%d;%s"):format(o.npc, o.yes and 1 or 0, o.time, o.rep)
  return true, nil, o.rep
end

-- Für die Antwort auf einen Gruß: { { s, class } … } in der Reihenfolge Widerspruch, offen, Bestätigung, je Gruppe
-- eigene vor fremden und die neuesten zuerst; nichts vom Grüßenden (theirs). Haben ns.FOREIGN_SURE Spieler dieselbe
-- Antwort in den letzten 30 Tagen gemeldet, bleibt sie weg, außer bei einem Widerspruch. Ältere zählen dabei nicht,
-- damit auch Bekanntes immer wieder bestätigt wird. Die Plätze vergibt Core/Comm.lua.
local RANK = { dev = 1, open = 2, sure = 3 }
function ns.TameableToShare(theirs)
  local all, fresh, now = {}, {}, clock()
  for _, s in ipairs((ns.db and type(ns.db.tameable) == "table" and ns.db.tameable) or {}) do
    local o = ns.ParseTameable(s)
    if o then
      local key = o.npc .. (o.yes and "+" or "-")
      if now - o.time < FRESH then fresh[key] = (fresh[key] or 0) + 1 end
      all[#all + 1] = { s = s, o = o, key = key, class = ns.TameableClass(o) }
    end
  end
  local out = {}
  for _, e in ipairs(all) do
    if (e.o.own or e.o.rep ~= theirs) and (e.class == "dev" or (fresh[e.key] or 0) < ns.FOREIGN_SURE) then out[#out + 1] = e end
  end
  table.sort(out, function(x, y)
    if x.class ~= y.class then return RANK[x.class] < RANK[y.class] end
    if x.o.own ~= y.o.own then return x.o.own end
    if x.o.time ~= y.o.time then return x.o.time > y.o.time end
    return x.s < y.s
  end)
  return out
end

-- Melder fremder Angaben, für die Herkunft (pruneVia in Core/Comm.lua)
function ns.ForeignTameableReps()
  local reps = {}
  for _, s in ipairs((ns.db and type(ns.db.tameable) == "table" and ns.db.tameable) or {}) do
    local o = ns.ParseTameable(s)
    if o and not o.own then reps[o.rep] = true end
  end
  return reps
end
