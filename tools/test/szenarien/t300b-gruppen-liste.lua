-- #300: Der Reiter „Gebiet“ mit zwei Gruppen – Überschriften mit Zahl, Reihenfolge, Vorauswahl, Wort der Einstufung,
-- Hinweise, Zähler in einer Zeile. Verborgene Tiere verraten weder Name noch Familie.
-- lädt: UI/Widgets.lua UI/Area.lua
local D, W = NS.Data, NS.W
local MAP, PLAIN = 990300, 990302
local FAM = 1
local function spots(n)
  local s = ""
  for i = 1, n do s = s .. ("%03d%03d"):format(10 + 20 * i, 510) end
  return s
end
local function beast(npc, cls, map, n)
  D.beasts[npc] = { de = "Geheimname" .. npc, fam = FAM, min = 10, max = 11, cls = cls }
  D.coords[npc] = { [map] = spots(n) }
end
for npc = 990311, 990315 do beast(npc, 0, MAP, 10) end
D.beasts[990313].de, D.beasts[990314].de = "Kurzens Tier", "König Tier"   -- gegen die Reihenfolge der Bytes
beast(990316, 1, MAP, 10)     -- Elite, viele Fundorte: besonders
beast(990321, 4, MAP, 20)     -- rar, viele Fundorte
beast(990322, 0, MAP, 2)      -- wenige Fundorte
for npc = 990351, 990353 do beast(npc, 0, PLAIN, 10) end
-- Lehrtiere: das rare und ein allgemeines bringen den ersten Rang der ersten Tier-Fähigkeit bei
for _, a in ipairs(D.abilities) do
  if a.source == "tame" then
    a.teach[#a.teach + 1] = { 990311, a.ranks[1].rank, 1 }
    a.teach[#a.teach + 1] = { 990321, a.ranks[1].rank, 1 }
    break
  end
end

-- nur das rare Tier gefunden: Es steht in der zweiten Gruppe und ist trotzdem vorausgewählt
local loc = { [990321] = { [MAP] = "AA" } }
ForeverHunterPetsCharDB = { discover = true, modeChosen = true, loc = loc }
Login({ loc = loc })

-- Aufbau mitschreiben
local pools, choose, texts = {}, nil, {}
local plainPool, plainDropdown, plainText = W.Pool, W.Dropdown, W.Text
W.Pool = function(create) local p = plainPool(create); pools[#pools + 1] = p; return p end
W.Dropdown = function(parent, width, options, onChange)
  choose = onChange
  return plainDropdown(parent, width, options, onChange)
end
W.Text = function(...) local t = plainText(...); texts[#texts + 1] = t; return t end
NS.CONTENT_W, NS.CONTENT_H = 876, 576
local canvas = CreateFrame()
canvas.Show_ = function() return true end
canvas.SetHint = function(self, h) self.hint = h end
NS.CreateMapCanvas = function() return canvas end
local window, pane = CreateFrame(), CreateFrame()
pane.GetParent = function() return window end
local area = NS.BuildArea(pane)

local function used(field)
  for _, p in ipairs(pools) do
    if p.used > 0 and rawget(p.items[1], field) then
      local out = {}
      for i = 1, p.used do out[i] = p.items[i] end
      return out
    end
  end
  return {}
end
local function rows() return used("sub") end
local function heads() return used("count") end
local function counter(start)
  for _, t in ipairs(texts) do if (t.text or ""):find(start, 1, true) then return t.text end end
end

-- ---- Entdeckermodus ----
choose(MAP)
local h, r = heads(), rows()
ok(#h == 2 and #r == 8, "zwei Überschriften, acht Tiere: " .. #h .. ", " .. #r)
ok(h[1].name.text == "Allgemeine Tiere" and h[1].count.text == "0/5", "allgemein: " .. h[1].count.text)
ok(h[2].name.text == "Besondere Tiere" and h[2].count.text == "1/3", "besonders: " .. h[2].count.text)
for i = 1, 5 do ok(r[i].why == nil, "Zeile " .. i .. " allgemein") end
ok(r[6].npc == 990321 and r[6].why and r[7].why and r[8].why, "danach die besonderen, das gefundene zuerst")
ok(r[6].name.text:find("Rar", 1, true) and r[6].name.text:find("Geheimname", 1, true), "gefunden: Name und „Rar“")
ok(r[8].sub.text == "Nur an wenigen Orten gesehen.", "verborgen, wenige Fundorte: " .. r[8].sub.text)
ok(r[1].sub.text == "Gehe auf die Pirsch und finde es.", "verborgen, allgemein: wie bisher")
local elite
for i = 1, 8 do
  local hidden = r[i].st == "unknown"
  if hidden then
    ok(not (r[i].name.text .. r[i].sub.text):find("Geheimname", 1, true)
      and not r[i].sub.text:find(NS.FamilyName(FAM), 1, true), "verborgen verrät nichts: Zeile " .. i)
  end
  if r[i].npc == 990316 then elite = r[i].name.text end
end
ok(elite and elite:find("Elite", 1, true), "Elite mit Wort")
ok(r[7].npc == 990316 and r[7].sub.text == "Es ist stärker als andere Tiere.", "verborgenes Elite-Tier: eigener Hinweis")
ok(canvas.hint == nil, "vorausgewählt ist das gefundene Tier (Karte ohne Hinweis)")
ok(counter("Du hast 1 von 8") == "Du hast 1 von 8 Tieren gefunden, darunter 1 besonderes", "Zähler, Einzahl")
r[8].scripts.OnClick(r[8])
ok(canvas.hint and canvas.hint:find("Quest", 1, true), "Klick auf das verborgene: Hinweis auf der Karte")

-- Gebiet ohne besondere Tiere: nur eine Überschrift, Zähler wie bisher
choose(PLAIN)
ok(#heads() == 1 and heads()[1].name.text == "Allgemeine Tiere", "ohne besondere: nur eine Überschrift")
ok(counter("Du hast 0 von 3") == "Du hast 0 von 3 Tieren gefunden", "Zähler ohne Zusatz")

-- ---- Komplettmodus ----
NS.char.discover = false
choose(MAP)
h, r = heads(), rows()
ok(h[1].count.text == "5" and h[2].count.text == "3", "Komplettmodus: nur die Zahl der Tiere")
local pos = {}
for i, row in ipairs(r) do pos[row.npc] = i end
ok(pos[990314] < pos[990313], "Umlaute eingeordnet: „König“ vor „Kurzens“")
for i = 1, 7 do
  local a, b = r[i], r[i + 1]
  if (a.why == nil) == (b.why == nil) and a.st == b.st then
    local ta, tb = NS.TeachInfo(a.npc, false) ~= nil, NS.TeachInfo(b.npc, false) ~= nil
    ok(ta or not tb, "in beiden Gruppen: bekannte Lehre zuerst, Zeile " .. i)
    if ta == tb then ok(W.SortKey(NS.BeastName(a.npc)) <= W.SortKey(NS.BeastName(b.npc)), "dann nach Namen, Zeile " .. i) end
  end
end
ok(r[7].why and r[8].why and r[8].name.text:find("Geheimname", 1, true), "Komplettmodus: Gruppen, alle mit Namen")
ok(counter("Tieren ist bekannt") and not counter("Tieren ist bekannt"):find("besonder", 1, true),
  "Komplettmodus: Zähler wie bisher")
