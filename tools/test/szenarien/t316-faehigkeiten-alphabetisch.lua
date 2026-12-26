-- #316: Reiter „Fähigkeiten“ – alphabetisch auch im deutschen Client (vorher Reihenfolge der Daten), das
-- Angriffstempo eingereiht, Ränge je Fähigkeit zusammen und aufsteigend. D.abilities bleibt, wie es ist.
-- lädt: UI/Widgets.lua UI/Abilities.lua
local D, W = NS.Data, NS.W
ForeverHunterPetsCharDB = { discover = false, modeChosen = true }
Login({ obs = {} })
ok(NS.lang == "de", "deutscher Client")

local before, ranks = {}, 0
for i, a in ipairs(D.abilities) do
  before[i] = a
  for _, r in ipairs(a.ranks) do if NS.RankShown(r) then ranks = ranks + 1 end end
end

-- Fähigkeiten in der Reihenfolge der Liste; at = Platz der ersten Zeile je Name
local function check(entries, what)
  local at, seen, sorted, together, last = {}, {}, true, true, nil
  for i, e in ipairs(entries) do
    if last and last.a == e.a then
      if e.r.rank <= last.r.rank then together = false end
    else
      if seen[e.a] then together = false end
      seen[e.a] = true
      if last and W.SortKey(last.name) > W.SortKey(e.name) then sorted = false end
      at[e.name] = at[e.name] or i
    end
    last = e
  end
  ok(sorted, what .. ": Namen alphabetisch")
  ok(together, what .. ": Ränge je Fähigkeit zusammen und aufsteigend")
  return at
end

local entries = NS.AbilityEntries()
local at = check(entries, "alle")
local function follows(x, y)
  ok(at[x] and at[y] and at[x] < at[y], x .. " vor " .. y)
end
follows("Tanz des Täuschers", "Überschall")
follows("Überschall", "Wildes Verwunden")
follows("Große Ausdauer", "Klaue")
follows("Langsamerer Angriff I", "Schleichen")
follows("Schleichen", "Schnellerer Angriff I")
for i, n in ipairs({ "II", "III", "IV", "V", "VI", "VII" }) do
  follows("Schnellerer Angriff " .. ({ "I", "II", "III", "IV", "V", "VI" })[i], "Schnellerer Angriff " .. n)
end
ok(#entries == ranks, "jeder Rang hat eine Zeile (" .. #entries .. " / " .. ranks .. ")")

local same = #before == #D.abilities
for i, a in ipairs(before) do if D.abilities[i] ~= a then same = false end end
ok(same, "D.abilities unverändert")

-- eine neue Fähigkeit, hinten angehängt wie nach dem Zähmen, steht an ihrem Platz
D.abilities[#D.abilities + 1] = { de = "Bätesten", en = "Test", kind = "family", source = "tame", families = {},
  teach = {}, ranks = { { id = 999316, rank = 1 } } }
at = check(NS.AbilityEntries(), "mit neuer Fähigkeit")
follows("Arkanwiderstand", "Bätesten")
follows("Bätesten", "Beißen")

-- mit Familienfilter bleibt es dabei
check(NS.AbilityEntries(1), "mit Familie")
