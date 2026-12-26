-- #314: Reiter „Gebiet“ – rotes x an der Kachel eines Rangs, der dem Jäger fehlt, dazu „Fehlt dir“ / „Hast du“ im
-- Tooltip der Kachel und „– fehlt dir“ / „– hast du“ in den Tooltips der Tiere. Nichts beim Angriffstempo und bei
-- Rängen, die im Entdeckermodus noch nicht entdeckt sind.
-- lädt: UI/Widgets.lua UI/Area.lua
local D, W = NS.Data, NS.W
local MAP, FULL, EMPTY = 990400, 990401, 990402
local GREEN, GREY = "0.25/1/0.25", "0.6/0.6/0.6"

local function beast(npc, map)
  D.beasts[npc] = { de = "Testtier" .. npc, fam = 1, min = 10, max = 11, cls = 0 }
  D.coords[npc] = { [map] = "510510530510550510570510590510610510" }
end
local TEACHER, OTHER, MANY, NOTHING = 990411, 990412, 990413, 990414
beast(TEACHER, MAP) beast(OTHER, MAP) beast(MANY, FULL) beast(NOTHING, EMPTY)

-- zwei Ränge zum Abschauen und ein Angriffstempo; MANY lehrt alles und füllt damit mehr als zwei Zeilen
local tames, trait = {}, nil
for _, a in ipairs(D.abilities) do
  if a.source == "tame" then
    if NS.Learnable(a) then
      for _, r in ipairs(a.ranks) do
        a.teach[#a.teach + 1] = { MANY, r.rank, 1 }
        tames[#tames + 1] = { a = a, r = r }
      end
    elseif not trait then
      trait = { a = a, r = a.ranks[1] }
    end
  end
end
local A, B = tames[1], tames[2]
A.a.teach[#A.a.teach + 1] = { TEACHER, A.r.rank, 1 }
B.a.teach[#B.a.teach + 1] = { TEACHER, B.r.rank, 1 }
trait.a.teach[#trait.a.teach + 1] = { TEACHER, trait.r.rank, 1 }

ForeverHunterPetsCharDB = { discover = false, modeChosen = true, known = { [B.r.id] = "t" } }
Login({})

-- Tooltip mitschreiben: Text und Farbe je Zeile
local lines = {}
local function color(r, g, b) return ("%s/%s/%s"):format(tostring(r), tostring(g), tostring(b)) end
GameTooltip = setmetatable({
  SetText = function(_, t, r, g, b) lines = { { t = t, c = color(r, g, b) } } end,
  AddLine = function(_, t, r, g, b) lines[#lines + 1] = { t = t, c = color(r, g, b) } end,
}, { __index = function() return function() end end })
local function line(text)
  for _, l in ipairs(lines) do if l.t:find(text, 1, true) then return l end end
end
local function hover(b) lines = {}; b.scripts.OnEnter(b) end

local pools, choose = {}, nil
local plainPool, plainDropdown = W.Pool, W.Dropdown
W.Pool = function(create) local p = plainPool(create); pools[#pools + 1] = p; return p end
W.Dropdown = function(parent, width, options, onChange)
  choose = onChange
  return plainDropdown(parent, width, options, onChange)
end
NS.CONTENT_W, NS.CONTENT_H = 876, 576
local canvas = CreateFrame()
canvas.Show_ = function() return true end
NS.CreateMapCanvas = function() return canvas end
local window, pane = CreateFrame(), CreateFrame()
pane.GetParent = function() return window end
local visible = true
pane.IsVisible = function() return visible end
local area = NS.BuildArea(pane)

local function pool(field)
  for _, p in ipairs(pools) do
    if p.items[1] and rawget(p.items[1], field) then return p end
  end
  return { used = 0, items = {} }
end
local function marked(b)
  ok(b.lack.disk.shown == b.lack.cross.shown, "Scheibe und x gemeinsam")
  return b.lack.cross.shown == true
end
-- Kachel eines Rangs: gleiche Reihenfolge wie rankList
local function tile(map, want)
  for i, e in ipairs(NS.ZoneProgress(map).rankList) do
    if e.r == want.r then return pool("lack").items[i] end
  end
end

-- ---- Komplettmodus: Kacheln ----
choose(MAP)
ok(pool("lack").used == 3, "drei Rang-Kacheln: " .. pool("lack").used)
ok(marked(tile(MAP, A)), "fehlender Rang: x")
hover(tile(MAP, A))
ok(lines[2].t == "Fehlt dir" and lines[2].c == GREEN, "fehlender Rang: „Fehlt dir“ in Grün unter dem Namen")
ok(not marked(tile(MAP, B)), "gelernter Rang: kein x")
hover(tile(MAP, B))
ok(lines[2].t == "Hast du" and lines[2].c == GREY, "gelernter Rang: „Hast du“ in Grau")
ok(not marked(tile(MAP, trait)), "Angriffstempo: kein x")
hover(tile(MAP, trait))
ok(not line("Fehlt dir") and not line("Hast du"), "Angriffstempo: kein Wort")

-- ---- Tooltips der Tiere: Zeile links und Lehrtier-Kachel ----
local function teacherRow()
  local p = pool("sub")
  for i = 1, p.used do if p.items[i].npc == TEACHER then return p.items[i] end end
end
local function checkBeast(where)
  local a, b, t = 0, 0, 0
  for _, l in ipairs(lines) do
    if l.t:find(" – fehlt dir", 1, true) then a = a + 1; ok(l.c == GREEN, where .. ": fehlt dir in Grün") end
    if l.t:find(" – hast du", 1, true) then b = b + 1; ok(l.c == GREY, where .. ": hast du in Grau") end
    if l.t:find(NS.AbilityName(trait.a), 1, true) then
      t = t + 1
      ok(l.c == "1/1/1" and not l.t:find(" – ", 1, true), where .. ": Angriffstempo weiß, ohne Wort")
    end
  end
  ok(a == 1 and b == 1 and t == 1, where .. ": je eine Zeile, " .. a .. "/" .. b .. "/" .. t)
end
hover(teacherRow())
checkBeast("Zeile")
local rounds
for _, p in ipairs(pools) do
  if p.used == 1 and rawget(p.items[1], "more") and not rawget(p.items[1], "lack") then rounds = p end
end
ok(rounds ~= nil, "Lehrtier-Kachel gefunden, ohne x")
hover(rounds.items[1])
checkBeast("Lehrtier-Kachel")

-- ---- höchstens ein „?“: Rang und Lehre unsicher ergaben „Rang 2??“ ----
local plainInfo = NS.TeachInfo
local function unsure(rankConf, teachConf)
  A.r.conf = rankConf
  NS.TeachInfo = function(npc, d)
    if npc ~= TEACHER then return plainInfo(npc, d) end
    return { { a = A.a, r = A.r, conf = teachConf } }
  end
  area:Render()
end
local Q = NS.CONF_UNSURE
local label = "Rang " .. A.r.rank
for _, c in ipairs({ { Q, Q, "Rang und Lehre unsicher" }, { nil, Q, "nur die Lehre unsicher" } }) do
  unsure(c[1], c[2])
  hover(pool("lack").items[1])
  ok(lines[1].t:sub(-#label - 1) == label .. "?", c[3] .. ", Kachel: " .. lines[1].t)
  hover(teacherRow())
  ok(line(label .. "? – fehlt dir") ~= nil, c[3] .. ", Zeile: " .. lines[2].t)
end
unsure(nil, NS.CONF_SURE)
hover(teacherRow())
ok(line(label .. " – fehlt dir") ~= nil, "belegt: kein „?“")
NS.TeachInfo = plainInfo
area:Render()

-- ---- Lernstand ändert sich bei offenem und bei verdecktem Reiter ----
NS.SetKnown(A.r, true)
ok(not marked(tile(MAP, A)), "gelernt bei offenem Reiter: x weg")
NS.SetKnown(A.r, false)
ok(marked(tile(MAP, A)), "Haken entfernt: x wieder da")
visible = false
local plainRender, drawn = area.Render, 0
area.Render = function(...) drawn = drawn + 1; return plainRender(...) end
NS.SetKnown(A.r, true)
ok(drawn == 0, "verdeckter Reiter: nicht gezeichnet")
visible = true
area:Render()
ok(not marked(tile(MAP, A)), "beim Öffnen aktuell")
NS.SetKnown(A.r, false)

-- ---- Wiederverwendete Kacheln und „+n“ ----
choose(FULL)
local p = pool("lack")
ok(#tames > p.used, "mehr Ränge als Kacheln: " .. #tames .. " > " .. p.used)
ok(marked(p.items[1]) or marked(p.items[2]), "volles Gebiet: x da")
ok(not marked(p.items[p.used]) and p.items[p.used].more.text:find("^%+"), "„+n“ ohne x")
for _, e in ipairs(tames) do NS.char.known[e.r.id] = "t" end
area:Render()
for i = 1, p.used do ok(not marked(p.items[i]), "alles gelernt: kein x auf Kachel " .. i) end
for _, e in ipairs(tames) do NS.char.known[e.r.id] = nil end
area:Render()
choose(MAP)
NS.char.known[B.r.id] = "t"
area:Render()
ok(marked(tile(MAP, A)) and not marked(tile(MAP, B)) and not marked(tile(MAP, trait)), "zurück im ersten Gebiet: stimmt wieder")

-- ---- Entdeckermodus: nicht entdeckt verrät nichts ----
NS.char.discover = true
area:Render()
for _, e in ipairs({ A, B, trait }) do
  local b = tile(MAP, e)
  ok(not marked(b), "nicht entdeckt: kein x")
  hover(b)
  ok(#lines == 1 and lines[1].t == "noch nicht entdeckter Rang", "nicht entdeckt: nur der bisherige Text")
end
local plainStudied, plainStatus = NS.Studied, NS.BeastStatus
NS.Studied = function(npc) return npc == TEACHER or plainStudied(npc) end
NS.BeastStatus = function(npc, map) return npc == TEACHER and "known" or plainStatus(npc, map) end
area:Render()
ok(marked(tile(MAP, A)) and not marked(tile(MAP, B)), "entdeckt: wie im Komplettmodus")
hover(tile(MAP, A))
ok(line("Fehlt dir") ~= nil, "entdeckt: „Fehlt dir“ im Tooltip")
