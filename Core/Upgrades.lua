-- Forever Hunter Pets · Was das aktive Pet lernen könnte: höhere Ränge von Fähigkeiten, die es schon hat (#340), und
-- Fähigkeiten, die es noch gar nicht hat (#347). Eine Stelle entscheidet, alle Anzeigen fragen sie: Tooltips
-- (UI/Tooltip.lua), Zeichen am Pet-Rahmen (UI/PetXP.lua), Zauberbuch (UI/SpellBook.lua), Banner beim Aufstieg
-- (UI/LearnAlert.lua), Kopf von „Ausbildung“ (UI/Training.lua) und Begleiterfenster (UI/PetWindow.lua).
-- Welches Tier den Rang lehrt, sagt keine davon.
--
-- Ohne Wildtierausbildung (5149) gibt es keinen dieser Hinweise: Auf Stufe 10 zähmt man erst Tiere auf Zeit und kann auch
-- danach noch nichts beibringen. Gesammelt wird trotzdem.
--
-- Zustand "new": Das Pet hat die Fähigkeit noch gar nicht, seine Familie darf sie lernen, der Jäger kennt einen Rang, Stufe
-- und Punkte reichen. Genannt wird der höchste passende.
-- Fehlt der Rang auch dem Jäger (#349), wird der nächste genannt, für den Stufe und Punkte reichen:
--   "missing"  ein Tier lehrt ihn: blauer Pfeil in Banner und „Ausbildung“
--   "trainer"  der Tierausbilder lehrt ihn: nur als Name in der Zeile „Beim Tierausbilder“
-- Beide stehen nur dort, nicht am Pet-Rahmen und in keinem Tooltip des Spiels.
-- Für eine Fähigkeit, die das Pet hat, drei Zustände, in dieser Reihenfolge geprüft:
--   "ok"       der Jäger kennt ihn, die Ausbildungspunkte reichen: lernbar (grün). Der höchste, denn Ränge lassen sich
--              überspringen, und die Punkte sind auf beiden Wegen gleich
--   "lacking"  er fehlt dem Jäger, die Punkte würden reichen (blau). Der nächste, sonst fragt man sich, was mit
--              den Rängen dazwischen ist. Auch unter einem Rang, den er kennt, der aber zu teuer ist: Im Endgame
--              kommen keine Punkte nach
--   "tp"       die Punkte reichen nicht (gelb); steht nur im Tooltip der Fähigkeit, ohne Pfeil. Ein Rang, den der
--              Jäger kennt, geht dabei vor
-- Ohne Punkte also nie ein Pfeil: Im Endgame sind sie ausgegeben, er bliebe sonst für immer stehen.
-- Ein Rang ohne bekannte Pet-Stufe zählt nie. „Fehlt dir“ gilt erst, wenn der Lernstand der Fähigkeit bekannt ist: Die
-- Wildtierausbildung war mit dieser Familie schon offen (ns.TrainingRead, #349), oder das Addon führt mindestens den Rang
-- des Pets als gelernt. Sonst sähe jeder, der das Addon neu hat, überall Ränge als fehlend, die er längst kennt.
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

-- Eigener Name des aktiven Pets; nil ohne Pet und wenn es keinen hat, dann heißt es für den Client wie seine Familie
function ns.PetName()
  if not (UnitName and UnitExists) then return nil end
  local ok, exists = pcall(UnitExists, "pet")
  if not (ok and ns.clean(exists)) then return nil end
  local ok2, name = pcall(UnitName, "pet")
  name = ok2 and ns.clean(name)
  if type(name) ~= "string" or name == "" or name == UNKNOWNOBJECT then return nil end
  local ok3, family = pcall(UnitCreatureFamily, "pet")
  if (ok3 and ns.clean(family) == name) or ns.FamilyName((ns.PetFamily())) == name then return nil end
  return name
end

-- freie Ausbildungspunkte des aktiven Pets (gesamt minus verbraucht) und die gesamten, oder nil. Ein frisch gezähmtes Tier
-- hat negative: Gerechnet wird mit dem genauen Wert, gezeigt wird wie im Spiel 0 (ns.ShownPoints, #347)
function ns.FreePoints()
  if not (C_PetInfo and C_PetInfo.GetPetTrainingPoints) then return nil end
  local ok, total, spent = pcall(C_PetInfo.GetPetTrainingPoints)
  total, spent = ok and tonumber(ns.clean(total)), ok and tonumber(ns.clean(spent))
  if not (total and spent) then return nil end
  return total - spent, total
end

-- Treuestufe des aktiven Pets aus dem Text des Clients, „(Treuestufe 2) Widerspenstig“: der Teil in der Klammer und die
-- Zahl, oder nil. Die Zahl in der Liste der Pets hinkt nach einem Aufstieg nach (docs/technik/api-befunde.md)
function ns.PetLoyalty()
  if not (C_PetInfo and C_PetInfo.GetPetLoyalty) then return nil end
  local ok, text = pcall(C_PetInfo.GetPetLoyalty)
  text = ok and ns.clean(text)
  if type(text) ~= "string" or text == "" then return nil end
  text = text:match("%((.-)%)") or text
  return text, tonumber(text:match("%d+"))
end

function ns.ShownPoints(free) return free and math.max(free, 0) end

-- Kennt der Jäger „Wildtierausbildung“? Nur ein klares Nein des Clients zählt; antwortet er nicht, gilt ja
local BEAST_TRAINING = 5149
function ns.HasBeastTraining()
  if not IsPlayerSpell then return true end
  local ok, has = pcall(IsPlayerSpell, BEAST_TRAINING)
  return not ok or ns.clean(has) ~= false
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

-- Zustand einer Fähigkeit, von der das Pet den Rang cur hat: { state, r, cur } oder nil. read: Der Lernstand ist bekannt;
-- sonst genügt dafür, dass der Rang des Pets oder ein höherer gelernt ist
local function judge(a, cur, level, fam, free, read)
  for _, r in ipairs(a.ranks) do
    if r.rank >= cur and ns.IsKnown(r) then read = true end
  end
  local ok, tp                  -- er kennt ihn: höchster bezahlbarer, höchster zu teurer
  local lacking, dear           -- er fehlt ihm: nächster bezahlbarer, nächster zu teurer
  for _, r in ipairs(a.ranks) do
    local known = ns.IsKnown(r)
    if r.rank > cur and r.level and r.level <= level and ns.RankShown(r) and (known or read) then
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

-- Zustand einer Fähigkeit, die das Pet noch nicht hat: { state = "new", r, cur = 0 } oder nil
local function fresh(a, level, fam, free)
  local best
  for _, r in ipairs(a.ranks) do
    if ns.IsKnown(r) and r.level and r.level <= level and ns.RankShown(r) and higher(r, best) then
      local cost = ns.NetCost(a, r, nil, fam)
      if not cost or cost == 0 or (free and cost <= free) then best = r end
    end
  end
  return best and ns.FamilyMay(a, fam) and { state = "new", r = best, cur = 0 } or nil
end

-- Zustand einer Fähigkeit, die weder Pet noch Jäger in einem passenden Rang haben: { state = "missing" oder "trainer", r,
-- cur = 0 } mit dem nächsten Rang, oder nil (#349)
local function absent(a, level, fam, free)
  local best
  for _, r in ipairs(a.ranks) do
    if not ns.IsKnown(r) and r.level and r.level <= level and ns.RankShown(r) and lower(r, best) then
      local cost = ns.NetCost(a, r, nil, fam)
      if not cost or cost == 0 or (free and cost <= free) then best = r end
    end
  end
  return best and ns.FamilyMay(a, fam) and { state = a.source == "trainer" and "trainer" or "missing", r = best, cur = 0 } or nil
end

-- Woran das Pet wiederzuerkennen ist: an seiner Nummer, sie bleibt nach Wegschicken und Rufen gleich. Nennt der Client
-- keine oder mehrere, steht die Familie dafür
local function petKey(fam)
  local num, n = nil, 0
  for id in pairs(ns.ActivePets and ns.ActivePets() or {}) do num, n = id, n + 1 end
  return n == 1 and ("n" .. num) or ("f" .. fam)
end

-- Zustände je Fähigkeit und das Kennzeichen des Pets
local function compute()
  if not (ns.db and ns.char) or not ns.HasBeastTraining() then return {} end
  local fam, ranks, level = ns.PetFamily(), ns.PetRanks(), ns.PetLevel()
  if not (fam and ranks and level) then return {} end
  local free, read, out = ns.FreePoints(), ns.TrainingRead(fam), {}
  for _, a in ipairs(ns.Data.abilities) do
    if ranks[a] then
      out[a] = judge(a, ranks[a], level, fam, free, read)
    elseif ns.Learnable(a) then
      out[a] = fresh(a, level, fam, free) or (read and absent(a, level, fam, free)) or nil
    end
  end
  return out, petKey(fam)
end

-- ---- Stand, einmal gerechnet und gemerkt ----
-- Gerechnet wird nur außerhalb des Kampfs; im Kampf bleibt der letzte Stand stehen und wird danach nachgeholt.
local current, key, dirty, pending = {}, nil, false, false
local listeners = {}
function ns.OnUpgradesChanged(fn) listeners[#listeners + 1] = fn end
local function notify()
  for _, fn in ipairs(listeners) do ns.SafeCall("upgrades", fn) end
end

-- Einstellung „Zeigen, was das Pet lernen kann“. Sie gilt für die Zeichen und Tooltips, nicht für Banner, Reiter und
-- Begleiterfenster (ns.LearnList, ns.LearnCount)
local function hints() return ns.db ~= nil and ns.db.ui.higherRanks ~= false end

-- ---- Gesehenes je Pet (#347, seit #349 für alle drei Zeichen) ----
-- Das Zeichen am Pet-Rahmen geht aus, sobald die Ausbildung offen war. Es kommt wieder mit etwas Neuem und beim nächsten
-- Aufstieg des Pets (ns.ForgetLearnSeen), zusammen mit dem Banner.
-- ForeverHunterPetsCharDB.learnSeen = { { pet = Kennzeichen, ids = { [Zauber-ID] = true oder "lacking" } } … }, zuletzt
-- Benutztes hinten. Gemerkt wird die ID des genannten Rangs: true war lernbar, "lacking" fehlte dem Jäger.
-- Neu ist ein höherer Rang als der gesehene, oder wenn aus „fehlt dir“ „lernbar“ wurde. Ein niedrigerer nicht: Nach dem
-- Ausbilden reichen die Punkte bei einer anderen Fähigkeit oft nur noch für weniger.
local SEEN_PETS = 30
-- Rangfolge am Pet-Rahmen: Höheres geht vor Neuem, Fehlendes steht hinten
local SIGN_ORDER = { ok = 1, new = 2, lacking = 3 }
local function seenEntry()
  for i, e in ipairs(ns.char and ns.char.learnSeen or {}) do
    if e.pet == key then return e, i end
  end
  return nil
end

local function seen(e, a, u)
  if not e then return false end
  for _, r in ipairs(a.ranks) do
    local was = e.ids[r.id]
    if was and r.rank >= u.r.rank and (was == true or u.state == "lacking") then return true end
  end
  return false
end

-- alles, was an diesem Pet ein Zeichen trägt, als gesehen merken; true, wenn etwas dazukam
local function markSeen()
  if not (ns.char and key) then return false end
  local e, i = seenEntry()
  local ids = {}
  for a, u in pairs(current) do
    if SIGN_ORDER[u.state] and not seen(e, a, u) then ids[u.r.id] = u.state == "lacking" and "lacking" or true end
  end
  if not next(ids) then return false end
  ns.char.learnSeen = ns.char.learnSeen or {}
  local list = ns.char.learnSeen
  if e then table.remove(list, i) else e = { pet = key, ids = {} } end
  for id, was in pairs(ids) do e.ids[id] = was end
  list[#list + 1] = e
  while #list > SEEN_PETS do table.remove(list, 1) end
  return true
end

-- Der Reiter „Ausbildung“ ist zu sehen (UI/Training.lua)
function ns.NoteLearnSeen()
  if markSeen() then notify() end
end

-- Das Pet ist aufgestiegen (UI/LearnAlert.lua): Was es lernen kann, gilt wieder als ungesehen
function ns.ForgetLearnSeen()
  local _, i = seenEntry()
  if not i then return end
  table.remove(ns.char.learnSeen, i)
  notify()
end

-- Die Wildtierausbildung ging auf: Das meldet ihr Zauber, der Tierausbilder hat keinen. Das Fenster bringt den Lernstand
-- manchmal erst mit (Core/Known.lua), deshalb gilt auch als gesehen, was kurz danach dazukommt. Ebenso, was durch das
-- Ausbilden entsteht, solange das Fenster offen ist (#349): Nach Beißen 3 käme sonst gleich der Pfeil für Beißen 4
local SEEN_AFTER = 5
local openedAt
local function justOpened()
  return openedAt ~= nil and GetTime ~= nil and GetTime() - openedAt <= SEEN_AFTER
end
ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spell)
  if ns.clean(unit) ~= "player" or ns.clean(spell) ~= BEAST_TRAINING then return end
  openedAt = GetTime and GetTime()
  ns.NoteLearnSeen()
end)

local function inTraining()
  if not (openedAt and GetTime) then return end
  local ok, shown = pcall(function() return ClassTrainerFrame:IsShown() and ns.BeastTrainingOpen() end)
  if ok and shown then openedAt = GetTime() end
end
ns.On("UNIT_PET_TRAINING_POINTS", inTraining)
ns.On("SPELLS_CHANGED", inTraining)

function ns.UpdateUpgrades()
  if ns.InCombat() then dirty = true; return end
  dirty = false
  current, key = compute()
  if justOpened() then markSeen() end
  notify()
end

-- Zustand einer Fähigkeit: { state, r = Rang, cur = Rangnummer des Pets, 0 ohne } oder nil
function ns.UpgradeOf(a) return a and hints() and current[a] or nil end

-- Zustand zu einem Zauber des Pets (Zauber-ID); nil, wenn es nicht der Rang ist, den das Pet gerade hat
function ns.UpgradeOfSpell(id)
  local hit = type(id) == "number" and ns.RankById(id)
  local u = hit and ns.UpgradeOf(hit.a)
  if u and u.cur == hit.r.rank then return u, hit.a end
  return nil
end

-- Für Banner und „Ausbildung“, damit beide dasselbe zeigen (#349). Erstens alles, was ein Zeichen trägt: neue Fähigkeiten,
-- höhere Ränge, dann alles, was dem Jäger fehlt, darin nach Name: { { a, state, r, name } … }. Zweitens die Namen der
-- Fähigkeiten, die er beim Tierausbilder bekäme. „Zu wenig TP“ fehlt hier mit Absicht: Kaum ein Pet kann
-- alle Fähigkeiten auf höchstem Rang bezahlen, die Liste wäre fast immer lang. Unabhängig von der Einstellung
local RANK_ORDER = { new = 1, ok = 2, lacking = 3, missing = 3 }
function ns.LearnList()
  local out, trainer = {}, {}
  for a, u in pairs(current) do
    local name = ns.AbilityName(a)
    local e = { a = a, state = u.state, r = u.r, name = name, key = ns.W and ns.W.SortKey(name) or name }
    if RANK_ORDER[u.state] then
      out[#out + 1] = e
    elseif u.state == "trainer" then
      trainer[#trainer + 1] = e
    end
  end
  local function byName(x, y) return x.key < y.key end
  table.sort(out, function(x, y)
    local ox, oy = RANK_ORDER[x.state], RANK_ORDER[y.state]
    if ox ~= oy then return ox < oy end
    return byName(x, y)
  end)
  table.sort(trainer, byName)
  for i, e in ipairs(trainer) do trainer[i] = e.name end
  return out, trainer
end

-- Wie viele Fähigkeiten das Pet jetzt lernen kann, neue und höhere Ränge zusammen
function ns.LearnCount()
  local n = 0
  for _, u in pairs(current) do
    if u.state == "new" or u.state == "ok" then n = n + 1 end
  end
  return n
end

-- Nur höhere Ränge (lernbar, fehlt dir), für den Tooltip des Pets
function ns.UpgradeList()
  local out = {}
  for _, u in ipairs(hints() and ns.LearnList() or {}) do
    if u.state == "ok" or u.state == "lacking" then out[#out + 1] = u end
  end
  return out
end

-- Neue Fähigkeiten, die man an diesem Pet noch nicht in der Ausbildung gesehen hat: so lange steht das gelbe Plus
function ns.NewCount()
  if not hints() then return 0 end
  local e, n = seenEntry(), 0
  for a, u in pairs(current) do
    if u.state == "new" and not seen(e, a, u) then n = n + 1 end
  end
  return n
end

-- Ein Zeichen fürs ganze Pet, nur aus dem, was noch nicht gesehen ist: höherer Rang lernbar, neue Fähigkeit, höherer Rang
-- fehlt dir
function ns.UpgradeSummary()
  if not hints() then return nil end
  local e, best = seenEntry(), nil
  for a, u in pairs(current) do
    local order = SIGN_ORDER[u.state]
    if order and (not best or order < SIGN_ORDER[best]) and not seen(e, a, u) then best = u.state end
  end
  return best
end

-- ---- Aussehen, überall gleich ----
-- Blau heißt Information, Grün Erfolg, Gelb Warnung (docs/konzept/entscheidungen.md); das Wort steht immer dabei. Das Gelb
-- der neuen Fähigkeit ist eine bewusste Ausnahme (#347)
local TEXT = { ok = "%s learnable", new = "%s learnable", lacking = "%s: you lack it", missing = "%s: you lack it",
  tp = "%s: not enough TP" }
local COLOR = { ok = { 0.25, 1, 0.25 }, new = { 1, 0.85, 0.1 }, lacking = { 0.4, 0.8, 1 }, missing = { 0.4, 0.8, 1 },
  tp = { 1, 0.85, 0.1 } }

-- „Rang 5 lernbar“, „Rang 5 fehlt dir“, „Rang 5: zu wenig TP“ und die Farbe dazu
function ns.UpgradeText(a, u)
  local c = COLOR[u.state]
  return L[TEXT[u.state]]:format(ns.RankLabel(a, u.r)), c[1], c[2], c[3]
end

-- „Beim Tierausbilder: Große Ausdauer, Natürliche Rüstung“, in Banner und „Ausbildung“ gleich (#349)
function ns.TrainerLine(names)
  return "|cff66ccff" .. L["From the pet trainer:"] .. "|r " .. table.concat(names, ", ")
end

-- „9 neue Fähigkeiten lernbar“ und die Farbe dazu
function ns.NewText(n)
  local c = COLOR.new
  return n == 1 and L["1 new ability learnable"] or L["%d new abilities learnable"]:format(n), c[1], c[2], c[3]
end

-- Plus: eigenes Bild, gelb mit dunklem Rand (#347).
-- Pfeil: das Bild des Clients für „besser“ an Gegenständen in der Tasche; für „fehlt dir“ entfärbt und blau getönt.
-- Dabei wird er viel dunkler als der grüne (Test am 30.12.2026). Deshalb liegt dasselbe Bild dann noch einmal
-- aufhellend darüber (glow); der schwarze Rand bleibt dabei schwarz.
local ARROW = "bags-greenarrow"
ns.PLUS_ICON = "Interface\\AddOns\\Forever-Hunter-Pets\\media\\plus"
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

-- state: "ok" grüner Pfeil, "lacking" und "missing" blauer Pfeil, "new" gelbes Plus, sonst verborgen
function ns.SetUpgradeArrow(tex, state)
  local blue = state == "lacking" or state == "missing"
  tex.glow:SetShown(blue)
  if state == "new" then
    tex:SetTexture(ns.PLUS_ICON)
    tex:SetTexCoord(0, 1, 0, 1)   -- das Atlas-Bild des Pfeils hat einen anderen Ausschnitt
    tex:SetDesaturated(false)
    tex:SetVertexColor(1, 1, 1)
    tex:Show()
    return
  end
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
