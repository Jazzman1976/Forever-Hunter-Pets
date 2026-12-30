-- Forever Hunter Pets · Höhere Ränge des aktiven Pets (#340): Könnte es von einer Fähigkeit, die es schon hat, einen
-- höheren Rang haben? Eine Stelle entscheidet, alle Anzeigen fragen sie: Tooltips (UI/Tooltip.lua), Pfeil am
-- Pet-Rahmen (UI/PetXP.lua) und Zauberbuch (UI/SpellBook.lua). Welches Tier den Rang lehrt, sagt keine davon.
--
-- Drei Zustände, in dieser Reihenfolge geprüft:
--   "ok"       der Jäger kennt ihn, die Trainingspunkte reichen: lernbar (grün). Der höchste, denn Ränge lassen sich
--              überspringen, und die Punkte sind auf beiden Wegen gleich
--   "lacking"  er fehlt dem Jäger, die Punkte würden reichen (blau). Der nächste, sonst fragt man sich, was mit
--              den Rängen dazwischen ist; nur über dem höchsten Rang, den er für diese
--              Pet-Stufe schon kennt
--   "tp"       die Punkte reichen nicht (gelb); steht nur im Tooltip der Fähigkeit, ohne Pfeil. Ein Rang, den der
--              Jäger kennt, geht dabei vor
-- Ohne Punkte also nie ein Pfeil: Im Endgame sind sie ausgegeben, er bliebe sonst für immer stehen.
-- Ein Rang ohne bekannte Pet-Stufe zählt nie. „Fehlt dir“ gilt erst, wenn der Lernstand der Fähigkeit bekannt ist: Das
-- Addon muss mindestens den Rang des Pets als gelernt führen. Sonst sähe jeder, der das Addon neu hat und die
-- Wildtierausbildung noch nicht geöffnet hat, überall Ränge als fehlend, die er längst kennt.
local _, ns = ...
local L = ns.L

-- ---- Stufe, Punkte und Kosten des aktiven Pets (bis #340 in UI/Training.lua) ----
function ns.PetLevel()
  if not (UnitExists and UnitLevel) then return nil end
  local ok, exists = pcall(UnitExists, "pet")
  if not (ok and ns.clean(exists)) then return nil end
  local ok2, level = pcall(UnitLevel, "pet")
  level = ok2 and tonumber(ns.clean(level))
  return (level and level > 0) and level or nil
end

-- freie Trainingspunkte des aktiven Pets (gesamt minus verbraucht), oder nil
function ns.FreePoints()
  if not (C_PetInfo and C_PetInfo.GetPetTrainingPoints) then return nil end
  local ok, total, spent = pcall(C_PetInfo.GetPetTrainingPoints)
  total, spent = ok and tonumber(ns.clean(total)), ok and tonumber(ns.clean(spent))
  if not (total and spent) then return nil end
  return total - spent
end

-- Was ein Rang dieses Pet kostet: Hat es schon einen niedrigeren Rang der Fähigkeit, zählt nur die
-- Differenz zu dessen Kosten (Beißen 4 kostet 10, mit Beißen 3 für 7 also 3). Gerechnet wird mit den Preisen
-- seiner Familie (#333). nil ohne Kostenangabe.
function ns.NetCost(a, r, petRank, fam)
  local price = ns.RankPrice(r, fam)
  if not price then return nil end
  local paid = 0
  if petRank and petRank > 0 then
    for _, x in ipairs(a.ranks) do
      if x.rank == petRank then paid = ns.RankPrice(x, fam) or 0 end
    end
  end
  return math.max(price - paid, 0)
end

-- ---- Die Regel ----
local function higher(x, y) return not y or x.rank > y.rank end
local function lower(x, y) return not y or x.rank < y.rank end

-- Zustand einer Fähigkeit, von der das Pet den Rang cur hat: { state, r, cur } oder nil
local function judge(a, cur, level, fam, free)
  local function fits(r) return r.level and r.level <= level and ns.RankShown(r) end
  local top                     -- höchster Rang für diese Stufe, den der Jäger kennt
  local read = false            -- Lernstand bekannt: Rang des Pets oder ein höherer ist gelernt
  for _, r in ipairs(a.ranks) do
    if ns.IsKnown(r) then
      if r.rank >= cur then read = true end
      if fits(r) and higher(r, top) then top = r end
    end
  end
  local ok, tp                  -- er kennt ihn: höchster bezahlbarer, höchster zu teurer
  local lacking, dear           -- er fehlt ihm: nächster bezahlbarer, nächster zu teurer
  for _, r in ipairs(a.ranks) do
    local known = ns.IsKnown(r)
    if r.rank > cur and fits(r) and (known or (read and higher(r, top))) then
      local cost = ns.NetCost(a, r, cur, fam)
      -- unbekannte Kosten gelten wie im Reiter „Ausbildung“ als bezahlbar, unbekannte Punkte sagen nichts
      if not cost or cost == 0 or (free and cost <= free) then
        if known then
          if higher(r, ok) then ok = r end
        elseif lower(r, lacking) then
          lacking = r
        end
      elseif free then
        if known then
          if higher(r, tp) then tp = r end
        elseif lower(r, dear) then
          dear = r
        end
      end
    end
  end
  if ok then return { state = "ok", r = ok, cur = cur } end
  if lacking then return { state = "lacking", r = lacking, cur = cur } end
  if tp or dear then return { state = "tp", r = tp or dear, cur = cur } end
  return nil
end

local function compute()
  if not (ns.db and ns.char) or ns.db.ui.higherRanks == false then return {} end
  local fam, ranks, level = ns.PetFamily(), ns.PetRanks(), ns.PetLevel()
  if not (fam and ranks and level) then return {} end
  local free, out = ns.FreePoints(), {}
  for a, cur in pairs(ranks) do out[a] = judge(a, cur, level, fam, free) end
  return out
end

-- ---- Stand, einmal gerechnet und gemerkt ----
-- Gerechnet wird nur außerhalb des Kampfs; im Kampf bleibt der letzte Stand stehen und wird danach nachgeholt.
local current, dirty, pending = {}, false, false
local listeners = {}
function ns.OnUpgradesChanged(fn) listeners[#listeners + 1] = fn end

function ns.UpdateUpgrades()
  if ns.InCombat() then dirty = true; return end
  dirty = false
  current = compute()
  for _, fn in ipairs(listeners) do ns.SafeCall("upgrades", fn) end
end

-- Zustand einer Fähigkeit: { state, r = Rang, cur = Rangnummer des Pets } oder nil
function ns.UpgradeOf(a) return a and current[a] or nil end

-- Zustand zu einem Zauber des Pets (Zauber-ID); nil, wenn es nicht der Rang ist, den das Pet gerade hat
function ns.UpgradeOfSpell(id)
  local hit = type(id) == "number" and ns.RankById(id)
  local u = hit and current[hit.a]
  if u and u.cur == hit.r.rank then return u, hit.a end
  return nil
end

-- Alle mit Pfeil (lernbar, fehlt dir), nach Name: { { a, state, r } … }. „Zu wenig TP“ fehlt hier mit Absicht:
-- Kaum ein Pet kann alle Fähigkeiten auf höchstem Rang bezahlen, die Liste wäre fast immer lang
function ns.UpgradeList()
  local out = {}
  for a, u in pairs(current) do
    if u.state ~= "tp" then out[#out + 1] = { a = a, state = u.state, r = u.r, name = ns.AbilityName(a) } end
  end
  table.sort(out, function(x, y)
    if x.state ~= y.state then return x.state == "ok" end
    return x.name < y.name
  end)
  return out
end

-- Ein Zeichen fürs ganze Pet: „lernbar“ geht vor, weil man es sofort erledigen kann
function ns.UpgradeSummary()
  local list = ns.UpgradeList()
  return list[1] and list[1].state or nil
end

-- ---- Aussehen, überall gleich ----
-- Blau heißt Information, Grün Erfolg, Gelb Warnung (docs/konzept/entscheidungen.md); das Wort steht immer dabei
local TEXT = { ok = "%s learnable", lacking = "%s: you lack it", tp = "%s: not enough TP" }
local COLOR = { ok = { 0.25, 1, 0.25 }, lacking = { 0.4, 0.8, 1 }, tp = { 1, 0.85, 0.1 } }

-- „Rang 5 lernbar“, „Rang 5 fehlt dir“, „Rang 5: zu wenig TP“ und die Farbe dazu
function ns.UpgradeText(a, u)
  local c = COLOR[u.state]
  return L[TEXT[u.state]]:format(ns.RankLabel(a, u.r)), c[1], c[2], c[3]
end

-- Pfeil: das Bild des Clients für „besser“ an Gegenständen in der Tasche; für „fehlt dir“ entfärbt und blau getönt.
-- Dabei wird er viel dunkler als der grüne (Test am 30.12.2026). Deshalb liegt dasselbe Bild dann noch einmal
-- aufhellend darüber (glow); der schwarze Rand bleibt dabei schwarz.
local ARROW = "bags-greenarrow"
local BLUE = { 0.35, 0.7, 1 }
function ns.CreateUpgradeArrow(parent, size)
  local tex = parent:CreateTexture(nil, "OVERLAY", nil, 6)
  tex:SetSize(size, size)
  tex.glow = parent:CreateTexture(nil, "OVERLAY", nil, 7)
  tex.glow:SetAllPoints(tex)
  tex:Hide()
  tex.glow:Hide()
  return tex
end

-- state: "ok" grün, "lacking" blau, sonst verborgen
function ns.SetUpgradeArrow(tex, state)
  local blue = state == "lacking"
  tex.glow:SetShown(blue)
  if not (blue or state == "ok") then tex:Hide(); return end
  tex:SetAtlas(ARROW)
  tex:SetDesaturated(blue)
  if blue then
    tex:SetVertexColor(BLUE[1], BLUE[2], BLUE[3])
    tex.glow:SetAtlas(ARROW)
    tex.glow:SetDesaturated(true)
    tex.glow:SetVertexColor(BLUE[1], BLUE[2], BLUE[3])
    tex.glow:SetBlendMode("ADD")
  else
    tex:SetVertexColor(1, 1, 1)
  end
  tex:Show()
end

-- ---- Wann neu gerechnet wird; mehrere Ereignisse in Folge ergeben einen Durchlauf ----
local function soon()
  if pending then return end
  pending = true
  ns.After(0.2, function()
    pending = false
    ns.SafeCall("upgrades", ns.UpdateUpgrades)
  end)
end
ns.OnKnownChanged(soon)       -- Lernstand, Pet gerufen oder gewechselt, Pet hat etwas gelernt (Core/Known.lua)
ns.OnShowConfChanged(soon)    -- „Unsichere Angaben zeigen“, neue Familie
ns.OnAbilitiesChanged(soon)   -- neue Ränge aus der Erhebung oder von anderen
ns.On("UNIT_PET_TRAINING_POINTS", soon)
ns.On("UNIT_LEVEL", function(unit) if ns.clean(unit) == "pet" then soon() end end)
ns.On("PLAYER_REGEN_ENABLED", function() if dirty then soon() end end)
