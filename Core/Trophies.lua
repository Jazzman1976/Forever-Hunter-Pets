-- Forever Hunter Pets · Trophäenwand, Logik (#291, Epic #185). Alle Tiere der Daten nach Familie und Skin geordnet,
-- wie ein Pokédex; im deutschen Client heißt ein Skin „Trophäe“. Die Ansicht steht in UI/Trophies.lua.
-- ns.TrophyIndex() ordnet die Tiere einmal je Sitzung (die Daten ändern sich zur Laufzeit nicht; neue Skin-Nummern aus
-- /fhp skins setzen ihn über ns.ResetTrophies zurück). ns.TrophyView(fam) setzt beim Zeichnen den Stand des Spielers ein:
-- - Entdeckermodus: Eine Trophäe und ihre Tiere gehen nur über „Tier studiert“ auf (ns.Studied, gezähmt oder mit
--   Wildtierkunde betrachtet); ein studiertes Tier deckt alle seine Trophäen auf. Bewusst anders als im Reiter
--   „Gebiet“, wo der Name ab der Fährte erscheint: Eine Trophäe soll man sich verdienen (Maintainer, 19.12.2026).
-- - Komplettmodus: alles offen, ohne Status.
-- Reihenfolge: Kacheln erst aufgedeckte, dann verborgene, jeweils nach Skin-Nummer; „Trophäe unbekannt“ (Tiere ohne
-- erfasste Skin-Nummer) am Ende. Tiere unter einer Kachel erst studierte, dann verborgene, jeweils nach Stufe (bei
-- „7–8“ zählt 7), bei gleicher Stufe nach Name. Ein Tier mit mehreren Skins steht unter jeder seiner Trophäen. Tiere
-- ohne Familie fehlen.
local _, ns = ...
local D = ns.Data

local index

function ns.ResetTrophies() index = nil end

-- { fams = { [fam] = { beasts = { npc … }, skins = { [disp] = { npc … } }, skinList = { disp … }, noSkin = { npc … } } },
--   famList = { fam … } }
function ns.TrophyIndex()
  if index then return index end
  index = { fams = {}, famList = {} }
  for npc in pairs(D.beasts) do
    local fam = ns.BeastFamily(npc)
    if fam then
      local f = index.fams[fam]
      if not f then
        f = { beasts = {}, skins = {}, skinList = {}, noSkin = {} }
        index.fams[fam] = f
        index.famList[#index.famList + 1] = fam
      end
      f.beasts[#f.beasts + 1] = npc
      local skins = ns.BeastSkins(npc)
      if #skins == 0 then f.noSkin[#f.noSkin + 1] = npc end
      for _, d in ipairs(skins) do
        if not f.skins[d] then
          f.skins[d] = {}
          f.skinList[#f.skinList + 1] = d
        end
        table.insert(f.skins[d], npc)
      end
    end
  end
  for _, f in pairs(index.fams) do
    table.sort(f.beasts)
    table.sort(f.skinList)
    table.sort(f.noSkin)
  end
  return index
end

-- Familien nach Namen in der Sprache des Clients
function ns.TrophyFamilies()
  local list = {}
  for _, fam in ipairs(ns.TrophyIndex().famList) do list[#list + 1] = fam end
  local key = {}
  for _, fam in ipairs(list) do key[fam] = ns.W and ns.W.SortKey(ns.FamilyName(fam)) or ns.FamilyName(fam) end
  table.sort(list, function(x, y)
    if key[x] ~= key[y] then return key[x] < key[y] end
    return x < y
  end)
  return list
end

-- Stand einer Familie: Zähler und Kacheln für die Ansicht
--   { total, studied, skins, skinsOpen, discover,
--     tiles = { { disp, open, beasts = { { npc, open, name, min } … } } …, { unknown = true, n } } }
-- Ein Tier ist „open“, wenn es im Entdeckermodus studiert ist, im Komplettmodus immer.
function ns.TrophyView(fam)
  local f = ns.TrophyIndex().fams[fam]
  local discover = ns.Discovering()
  local view = { total = 0, studied = 0, skins = 0, skinsOpen = 0, discover = discover, tiles = {} }
  if not f then return view end
  local open, names, mins = {}, {}, {}
  for _, npc in ipairs(f.beasts) do
    open[npc] = not discover or ns.Studied(npc)
    if open[npc] then view.studied = view.studied + 1 end
    names[npc] = ns.BeastName(npc)
    local b = ns.BeastInfo(npc)
    mins[npc] = b and b.min or 999
  end
  view.total = #f.beasts
  local key = {}
  for npc, n in pairs(names) do key[npc] = ns.W and ns.W.SortKey(n) or n end
  local function byOrder(x, y)
    if open[x] ~= open[y] then return open[x] end
    if mins[x] ~= mins[y] then return mins[x] < mins[y] end
    if key[x] ~= key[y] then return key[x] < key[y] end
    return x < y
  end
  local shown, hidden = {}, {}
  for _, d in ipairs(f.skinList) do
    local list = {}
    for _, npc in ipairs(f.skins[d]) do list[#list + 1] = npc end
    table.sort(list, byOrder)
    local tile = { disp = d, open = false, beasts = {} }
    for _, npc in ipairs(list) do
      if open[npc] then tile.open = true end
      tile.beasts[#tile.beasts + 1] = { npc = npc, open = open[npc], name = names[npc], min = mins[npc] }
    end
    table.insert(tile.open and shown or hidden, tile)
  end
  view.skins = #f.skinList
  view.skinsOpen = #shown
  for _, t in ipairs(shown) do view.tiles[#view.tiles + 1] = t end
  for _, t in ipairs(hidden) do view.tiles[#view.tiles + 1] = t end
  if #f.noSkin > 0 then view.tiles[#view.tiles + 1] = { unknown = true, n = #f.noSkin } end
  return view
end

-- Zähler der Familienliste: „3 / 12“ (studierte von allen), im Komplettmodus nur die Gesamtzahl
function ns.TrophyCount(fam)
  local f = ns.TrophyIndex().fams[fam]
  if not f then return "" end
  if not ns.Discovering() then return tostring(#f.beasts) end
  local n = 0
  for _, npc in ipairs(f.beasts) do if ns.Studied(npc) then n = n + 1 end end
  return n .. " / " .. #f.beasts
end
