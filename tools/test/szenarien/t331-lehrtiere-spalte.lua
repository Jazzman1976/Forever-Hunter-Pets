-- #331: Reiter „Gebiet“ – die zweite Spalte unter der Karte beginnt bei 82, damit passen 12 Lehrtiere in eine Reihe und
-- 24 in zwei; erst ab dem 25. steht „+n“. Fähigkeiten: 13 je Reihe. Breiten von Texten misst der Mock nicht.
-- lädt: UI/Widgets.lua UI/Area.lua
local D, W = NS.Data, NS.W
local FITS, MORE = 990400, 990401   -- Gebiete mit 24 und 25 Lehrtieren
local RIGHT_W = 876 - 400 - 12      -- so breit wie die Karte

local tames = {}
for _, a in ipairs(D.abilities) do
  if a.source == "tame" and NS.Learnable(a) then
    for _, r in ipairs(a.ranks) do tames[#tames + 1] = { a = a, r = r } end
  end
end
-- n Lehrtiere in einem Gebiet, zusammen lehren sie die ersten ranks Ränge
local function fill(map, first, n, ranks)
  for i = 1, n do
    D.beasts[first + i] = { de = "Testtier" .. first + i, fam = 1, min = 10, max = 11, cls = 0 }
    D.coords[first + i] = { [map] = "510510530510550510570510590510610510" }
  end
  for i = 1, math.max(n, ranks) do
    local e = tames[(i - 1) % ranks + 1]
    e.a.teach[#e.a.teach + 1] = { first + (i - 1) % n + 1, e.r.rank, 1 }
  end
end
ok(#tames >= 27, "genug Ränge für die Prüfung: " .. #tames)
fill(FITS, 990500, 24, 26)
fill(MORE, 990600, 25, 27)

ForeverHunterPetsCharDB = { discover = false, modeChosen = true, known = {} }
Login({})

-- Lage der Kacheln und Texte mitschreiben
local pools, choose, texts = {}, nil, {}
local plainPool, plainDropdown, plainText = W.Pool, W.Dropdown, W.Text
W.Pool = function(create)
  local p = plainPool(function(...)
    local b = create(...)
    b.SetPoint = function(self, _, _, _, x, y) self.x, self.y = x, y end
    return b
  end)
  pools[#pools + 1] = p
  return p
end
W.Dropdown = function(parent, width, options, onChange)
  choose = onChange
  return plainDropdown(parent, width, options, onChange)
end
W.Text = function(...)
  local fs = plainText(...)
  local set = fs.SetText
  fs.SetText = function(self, t) texts[t or ""] = true; return set(self, t) end
  return fs
end
NS.CONTENT_W, NS.CONTENT_H = 876, 576
local canvas = CreateFrame()
canvas.Show_ = function() return true end
NS.CreateMapCanvas = function() return canvas end
local window, pane = CreateFrame(), CreateFrame()
pane.GetParent = function() return window end
pane.IsVisible = function() return true end
NS.BuildArea(pane)

-- Kacheln der Lehrtiere (ohne x) und der Ränge (mit x, #314)
local function tiles(ranks)
  for _, p in ipairs(pools) do
    local b = p.items[1]
    if b and rawget(b, "more") and (rawget(b, "lack") ~= nil) == ranks then return p end
  end
end
-- Kacheln je Reihe, von oben nach unten
local function lines(p)
  local out, y = {}, nil
  for i = 1, p.used do
    local b = p.items[i]
    if b.y ~= y then out[#out + 1] = 0; y = b.y end
    out[#out] = out[#out] + 1
  end
  return table.concat(out, "/")
end

-- ---- 24 Lehrtiere, 26 Ränge: alles zu sehen ----
choose(FITS)
local p = NS.ZoneProgress(FITS)
ok(#p.teacherList == 24 and #p.rankList == 26, "24 Lehrtiere, 26 Ränge: " .. #p.teacherList .. ", " .. #p.rankList)
local beasts, ranks = tiles(false), tiles(true)
ok(lines(beasts) == "12/12", "Lehrtiere in zwei Reihen zu 12: " .. lines(beasts))
ok(beasts.items[24].more.text == "", "kein „+n“ bei 24 Lehrtieren")
ok(beasts.items[1].x == 82 and beasts.items[13].x == 82, "beide Reihen beginnen bei 82")
ok(beasts.items[12].x + 30 <= RIGHT_W, "die 12. Kachel bleibt über der Breite der Karte: " .. beasts.items[12].x + 30)
ok(lines(ranks) == "13/13", "Fähigkeiten in zwei Reihen zu 13: " .. lines(ranks))
ok(ranks.items[26].more.text == "", "kein „+n“ bei 26 Rängen")
ok(ranks.items[1].x == 82, "Fähigkeiten beginnen in derselben Spalte")
ok(ranks.items[13].x + 25 <= RIGHT_W, "die 13. Kachel bleibt über der Breite der Karte: " .. ranks.items[13].x + 25)

-- ---- eins mehr: „+2“ auf dem letzten Platz ----
choose(MORE)
ok(#NS.ZoneProgress(MORE).teacherList == 25, "25 Lehrtiere")
ok(lines(beasts) == "12/12" and beasts.items[24].more.text == "+2", "25 Lehrtiere: 23 Kacheln und „+2“")
ok(lines(ranks) == "13/13" and ranks.items[26].more.text == "+2", "27 Ränge: 25 Kacheln und „+2“")

-- ---- Titel ----
ok(texts["Lehrtiere"] and texts["Tiere"] and texts["Fähigkeiten"], "deutsche Titel unverändert")
ok(not texts["Teachers"], "der englische Titel ist übersetzt")
