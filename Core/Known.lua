-- Forever Hunter Pets · Lernstand: welche Ränge schon gelernt sind. Gespeichert je Charakter unter
-- der Zauber-ID des Rangs. Ränge gelten einzeln: Rang 3 schließt Rang 2 nicht ein.
--
-- Zwei Quellen, der Wert merkt sich die Herkunft:
--   "t"  stand im Fenster „Wildtierausbildung“ oder kam mit der Meldung „Ihr habt einen neuen
--        Zauber erlernt“ – das kennt der Jäger und kann es lehren
--   "m"  von Hand abgehakt
-- Automatisch kommt nur dazu, entfernt wird nichts: das Ausbildungsfenster zeigt immer nur, was
-- die Familie des gerade aktiven Pets lernen kann.
--
-- Was das aktive Pet kann, ist keine Quelle: Ein frisch gezähmtes Tier bringt seinen Rang mit, der
-- Jäger lernt ihn aber erst, wenn es ihn im Kampf oft genug eingesetzt hat. Bis Version 0.2.0 trug
-- das Addon solche Ränge als "p" ein – zu früh: wer sich darauf verließ, ließ das Tier zu früh frei.
local _, ns = ...
local L = ns.L
local D = ns.Data

local listeners = {}
function ns.OnKnownChanged(fn) listeners[#listeners + 1] = fn end
local function changed()
  for _, fn in ipairs(listeners) do ns.SafeCall("known", fn) end
end

function ns.IsKnown(r)
  return ns.char ~= nil and ns.char.known[r.id] ~= nil
end

-- Lernstand eines Rangs für Tooltips (#314): „known“ (hast du, grau) oder „lacking“ (fehlt dir, grün), dazu die Farbe.
-- Das Wort setzt die Stelle selbst dazu, nie die Farbe allein. nil, wenn es nichts zu lernen gibt (Angriffstempo).
function ns.KnownState(a, r)
  if not (ns.char and r and ns.Learnable(a)) then return nil end
  if ns.IsKnown(r) then return "known", 0.6, 0.6, 0.6 end
  return "lacking", 0.25, 1, 0.25
end

-- Haken von Hand setzen oder entfernen
function ns.SetKnown(r, on)
  if on then ns.char.known[r.id] = ns.char.known[r.id] or "m" else ns.char.known[r.id] = nil end
  changed()
end

function ns.KnownCount()
  local n = 0
  for _ in pairs(ns.char.known) do n = n + 1 end
  return n
end

-- Nimmt erkannte Ränge auf und meldet die neuen im Chat. found = { { a = , r = }, … }
local RANKING = { m = 1, t = 2 }
local function absorb(found, source)
  local known, fresh = ns.char.known, {}
  for _, f in ipairs(found) do
    local old = known[f.r.id]
    if not old then
      local rank = ns.RankLabel(f.a, f.r)
      fresh[#fresh + 1] = ns.AbilityName(f.a) .. (rank ~= "" and (" (" .. rank .. ")") or "")
    end
    if not old or RANKING[source] > (RANKING[old] or 0) then known[f.r.id] = source end
  end
  if #fresh > 0 then
    table.sort(fresh)
    ns.Print((#fresh == 1 and L["1 rank added to your learned list: %s"] or L["%d ranks added to your learned list: %s"])
      :format(#fresh == 1 and table.concat(fresh) or #fresh, table.concat(fresh, ", ")))
    changed()
  end
end

-- ---- Das aktive Pet: nur zur Anzeige, nie als Lernstand ----
-- IsSpellKnown(id, true) sagt je Rang, ob das Pet ihn gerade beherrscht.
function ns.PetKnows(r)
  if not (IsSpellKnown and UnitExists) then return false end
  local ok, exists = pcall(UnitExists, "pet")
  if not (ok and ns.clean(exists)) then return false end
  local ok2, has = pcall(IsSpellKnown, r.id, true)
  return ok2 and ns.clean(has) and true or false
end

-- Alte "p"-Einträge (bis 0.2.0) sind von echten nicht zu unterscheiden und fliegen raus; was der
-- Jäger wirklich kennt, steht beim nächsten Öffnen der Wildtierausbildung wieder da.
ns.On("PLAYER_LOGIN", function()
  if not ns.char then return end
  for id, source in pairs(ns.char.known) do
    if source == "p" then ns.char.known[id] = nil end
  end
end)

-- Familien, mit denen die Wildtierausbildung dieses Jägers schon vollständig gelesen ist (#349):
-- ForeverHunterPetsCharDB.trainingRead = { [Familie] = true }. Erst dann heißt „nicht im Lernstand“ auch „fehlt ihm“. Je
-- Familie, weil das Fenster nur zeigt, was die Familie des gerufenen Pets lernen kann: Nach dem Öffnen mit einer Katze
-- weiß das Addon nichts über Wutgeheul.
function ns.TrainingRead(fam)
  return ns.char ~= nil and ns.char.trainingRead ~= nil and ns.char.trainingRead[fam] == true
end

local function noteTrainingRead()
  local fam = ns.PetFamily()
  if not (ns.char and fam) or ns.TrainingRead(fam) then return end
  ns.char.trainingRead = ns.char.trainingRead or {}
  ns.char.trainingRead[fam] = true
  changed()
end

-- Der höchste Rang je Fähigkeit, den das aktive Pet beherrscht: { [Fähigkeit] = Rang }, nil ohne Pet.
-- IsSpellKnown meldet nur den aktiven Rang; wie im Spielfenster gelten die niedrigeren damit als erlernt.
function ns.PetRanks()
  if not (IsSpellKnown and UnitExists) then return nil end
  local ok, exists = pcall(UnitExists, "pet")
  if not (ok and ns.clean(exists)) then return nil end
  local ranks = {}
  for _, a in ipairs(D.abilities) do
    if ns.Learnable(a) then
      for _, r in ipairs(a.ranks) do
        local ok2, has = pcall(IsSpellKnown, r.id, true)
        if ok2 and ns.clean(has) and r.rank > (ranks[a] or 0) then ranks[a] = r.rank end
      end
    end
  end
  return ranks
end

-- Das aktive Pet kann den Rang, der Jäger aber noch nicht (#278). Nur Ränge, die man von Tieren abschaut: Was der
-- Tierausbilder lehrt, kann ein Pet nur vom Jäger haben. Davor warnen die Liste „Fähigkeiten“, der Tooltip des
-- Zaubers und das Menü des Pets vor „Freilassen“ – überall mit demselben Kennzeichen (ns.PetAheadMark).
function ns.PetAhead(a, r)
  return a.source == "tame" and ns.Learnable(a) and not ns.IsKnown(r) and ns.PetKnows(r)
end

-- Alle solchen Ränge des aktiven Pets: { { a = Fähigkeit, r = Rang } … }, leer ohne Pet
function ns.PetAheadList()
  local out = {}
  if not UnitExists then return out end
  local ok, exists = pcall(UnitExists, "pet")
  if not (ok and ns.clean(exists)) then return out end
  for _, a in ipairs(D.abilities) do
    for _, r in ipairs(a.ranks) do
      if ns.PetAhead(a, r) then out[#out + 1] = { a = a, r = r } end
    end
  end
  return out
end

-- Kennzeichen dafür: „!“ (steht für jede Warnung) und ein Wort, in Orange – nie die Farbe allein. Zwischen „!“ und
-- Wort ein geschütztes Leerzeichen (U+00A0), damit kein Umbruch das Zeichen allein stehen lässt
function ns.PetAheadMark(text)
  return "|cffffa633!\194\160" .. text .. "|r"
end

-- ---- Quelle 1: das Fenster „Wildtierausbildung“ ----
-- Forever zeigt es als Trainer-Fenster ohne NPC. Jede Zeile nennt Name, Status, Icon, Pet-Stufe und
-- Rang („Beißen | used | 132278 | 16 | Rang 3“), aber keine Zauber-ID – zugeordnet wird über den Namen.
-- Rang zu einer Zauber-ID (nur, was man lernen kann): { a = Fähigkeit, r = Rang } oder nil. Auch für die
-- geteilten Lesungen (ns.RankById, Core/Readings.lua, #67)
local byId, byName
ns.OnAbilitiesChanged(function() byId, byName = nil, nil end)
local function rankById(id)
  if not byId then
    byId = {}
    for _, a in ipairs(D.abilities) do
      if ns.Learnable(a) then
        for _, r in ipairs(a.ranks) do byId[r.id] = { a = a, r = r } end
      end
    end
  end
  return byId[id]
end
ns.RankById = rankById

local function abilityByName(name)
  if not byName then
    byName = {}
    for _, a in ipairs(D.abilities) do
      if ns.Learnable(a) then
        -- Namen in den Daten nur, soweit erhoben: aus einem deutschen Client gibt es keinen englischen
        for _, name in ipairs({ a.de or false, a.en or false, ns.AbilityName(a) }) do
          if name then byName[name] = a end
        end
      end
    end
  end
  return byName[name]
end

local function isHunter()
  if not UnitClass then return true end
  local ok, _, class = pcall(UnitClass, "player")
  return not ok or ns.clean(class) == "HUNTER"
end

local function trainerOpen()
  if not (GetNumTrainerServices and GetTrainerServiceInfo and isHunter()) then return false end
  return not (IsTradeskillTrainer and ns.clean(IsTradeskillTrainer()))
end

-- Steht ein NPC dahinter, ist es der Tierausbilder in der Stadt, sonst die eigene Wildtierausbildung (#32). Ist
-- zugleich ein Händler, Stallmeister oder Lehrer angesprochen, gibt es aber auch bei der Wildtierausbildung einen
-- NPC. Im Spiel beobachtet (18.10.2026): Forever meldet das Wirken von „Wildtierausbildung“ (5149) erst nach
-- TRAINER_SHOW; die Wildtierausbildung schließt das Fenster von Händler, Lehrer oder Tierausbilder, und dessen
-- TRAINER_CLOSED kommt erst danach. Deshalb:
--   - bei TRAINER_SHOW entscheidet der NPC (oder ein Wirken von 5149 in den CAST_WINDOW Sekunden davor);
--   - jedes Wirken von 5149 stellt danach auf Wildtierausbildung;
--   - eine Liste mit einem Rang, den der Tierausbilder nie lehrt (Beißen, Klaue …), ist die Wildtierausbildung;
--   - TRAINER_CLOSED setzt nichts zurück, erst das nächste TRAINER_SHOW entscheidet neu.
-- Gelesen wird frühestens READ_AFTER nach dem Öffnen (readTrainerAll nach READ_AFTER, TRAINER_UPDATE ab READ_AFTER).
-- 1,5 s statt 0,4 s (#111): In den ersten Augenblicken nach dem Öffnen verschiebt und ändert sich das Fenster noch
-- (Beobachtung vom 18.11.2026, erst 1,0 s, nach dem Test 1,5 s). Die Auswahl des Knopfs kommt erst nach dem Lesen und
-- dem Zurückstellen der Filter (SELECT_AFTER).
local BEAST_TRAINING, CAST_WINDOW, READ_AFTER, SELECT_AFTER = 5149, 3, 1.5, 2.1
local EMPTY_WINDOW = 5   -- so lange nach dem Zauber zählt eine leere Liste (#349)
local castAt          -- GetTime() des letzten Wirkens von 5149
local shownAt         -- GetTime() des letzten TRAINER_SHOW
local openedAs        -- "npc" oder "beast", entschieden bei TRAINER_SHOW, nachgeführt durch Wirken und Liste
local function npcThere()
  local ok, npc = pcall(UnitExists, "npc")
  return ok and ns.clean(npc) and true or false
end
local function decide()
  local ago = castAt and GetTime and (GetTime() - castAt)
  local npc = npcThere()
  shownAt = GetTime and GetTime()
  openedAs = (ago and ago >= 0 and ago <= CAST_WINDOW) and "beast" or (npc and "npc" or "beast")
  -- zum Nachsehen in den SavedVariables (Core/Survey.lua schreibt es in lastRead)
  ns.trainerDecision = { npc = npc, castAgo = ago and math.floor(ago * 10 + 0.5) / 10 or nil, as = openedAs }
end
-- Die Liste selbst: Steht ein Rang darin, den nur die Wildtierausbildung kennt? Und einer, den die Daten vom
-- Tierausbilder kennen (#16)? Gemerkt je Liste (Zeilenzahl, erste und letzte Zeile): TRAINER_UPDATE kommt oft,
-- die Tooltip-Abfragen nur, wenn sich die Liste ändert.
local list = {}
local function rowName(i)
  local ok, name = pcall(GetTrainerServiceInfo, i)
  return ok and tostring(ns.clean(name)) or ""
end
local function scanList()
  local ok, n = pcall(GetNumTrainerServices)
  n = ok and tonumber(ns.clean(n)) or 0
  local sig = n > 0 and (n .. "|" .. rowName(1) .. "|" .. rowName(n)) or "0"
  if sig ~= list.sig then
    list.sig, list.trainer, list.beast = sig, false, false
    for i = 1, math.min(n, 200) do
      local id = ns.TrainerServiceId and ns.TrainerServiceId(i)
      if id and ns.IsDataTrainerRank(id) then list.trainer = true end
      if id and ns.IsDataBeastRank and ns.IsDataBeastRank(id) then list.beast = true end
    end
  end
  return list
end
local function atNpc()
  if openedAs == "beast" then return false end
  if scanList().beast then
    openedAs = "beast"
    if ns.trainerDecision then ns.trainerDecision.as, ns.trainerDecision.byList = "beast", true end
    return false
  end
  if openedAs then return true end
  return npcThere()
end

ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
  if ns.clean(unit) ~= "player" or ns.clean(spellID) ~= BEAST_TRAINING or not GetTime then return end
  castAt = GetTime()
  local d = ns.trainerDecision
  if openedAs == "npc" and d then
    d.as, d.lateCast = "beast", shownAt and math.floor((castAt - shownAt) * 100 + 0.5) / 100 or nil
  end
  openedAs = "beast"
end)

-- Auch der Jägerlehrer ist ein Trainer mit NPC (#16). Tierausbilder ist eine Liste nur, wenn eine Zeile einen
-- Rang trägt, den die mitgelieferten Daten vom Tierausbilder kennen – unabhängig von Sprache und NPC.
local function isPetTrainer() return scanList().trainer end

-- Rang einer Zeile über Name und Rangtext; kurz nach dem Öffnen fehlt der Rangtext noch, dann entscheidet
-- die Pet-Stufe des Rangs. Nur noch Rückfall, wenn der Tooltip keine Zauber-ID nennt.
local function rankByText(name, level, rankText)
  local a = type(name) == "string" and abilityByName(name)
  if not a then return nil end
  local rank = type(rankText) == "string" and tonumber(rankText:match("%d+"))
  for _, r in ipairs(a.ranks) do
    if (rank and r.rank == rank) or (not rank and level and r.level == level) then return { a = a, r = r } end
  end
  return nil
end

-- Rang der Zeile i: über die Zauber-ID aus dem Tooltip der Zeile – eindeutig, unabhängig von Name, Rangtext
-- und Sprache (16.10.2026). ids sind die IDs, die die Erhebung beim selben Lesen schon erfragt hat.
local function rankOfRow(i, ids, name, level, rankText)
  local id = (ids and ids[i]) or (ns.TrainerServiceId and ns.TrainerServiceId(i))
  return (id and rankById(id)) or rankByText(name, level, rankText)
end

-- Wildtierausbildung: jede Zeile ist ein Rang, den der Jäger kennt, gleich mit welchem Status.
-- Die Liste des Tierausbilders in der Stadt ist dagegen sein Angebot und bleibt außen vor; was man
-- dort lernt, meldet die Systemnachricht (siehe unten).
-- Die drei Filter des Fensters (#111): Was ausgeblendet ist, liefert GetTrainerServiceInfo nicht. Die Erhebung zählt
-- eine Lesung deshalb nur, wenn alle drei eingeblendet sind; sonst fehlen Zeilen, und ohne „Bereits bekannt“ fehlt der
-- aktuelle Rang, Aufpreise sähen wie volle Preise aus (Bär, 08.11.2026: Große Ausdauer R2 mit 5 statt 10).
local FILTERS = { "available", "unavailable", "used" }
local function filterShown(kind)
  if not GetTrainerServiceTypeFilter then return true end
  local ok, v = pcall(GetTrainerServiceTypeFilter, kind)
  return not ok or ns.clean(v) ~= false
end
local function allFiltersShown()
  for _, kind in ipairs(FILTERS) do
    if not filterShown(kind) then return false end
  end
  return true
end

local function readTrainer()
  if not trainerOpen() then return end
  -- Erhebung (Core/Survey.lua) liest beide Listen, der Lernstand nur die Wildtierausbildung
  local npc = atNpc()
  ns.trainerIds = nil
  -- Ohne einen einzigen Pet-Rang aus den Daten ist es weder Wildtierausbildung noch Tierausbilder: der
  -- Jägerlehrer, oder seine Liste kurz nach dem Wirken von 5149, bevor die Wildtierausbildung sie ersetzt (#34)
  local l = scanList()
  if not (l.trainer or l.beast) then
    -- Eine leere Liste der Wildtierausbildung ist auch eine Auskunft: Der Jäger kennt noch nichts für diese Familie (#349).
    -- Nur kurz nach ihrem Zauber und nur bei einer echten 0, nicht bei einem geheimen Wert
    local okN, n = pcall(GetNumTrainerServices)
    if okN and ns.clean(n) == 0 and openedAs == "beast" and castAt and GetTime() - castAt <= EMPTY_WINDOW
      and allFiltersShown() and not ns.InCombat() then
      noteTrainingRead()
    end
    return
  end
  if npc and not isPetTrainer() then return end   -- Jägerlehrer: nichts erheben
  -- full: alle Filter eingeblendet, die Liste ist vollständig; nur dann zählt die Lesung für die Erhebung (#111)
  if ns.SurveyTrainer then ns.SafeCall("survey", ns.SurveyTrainer, npc, allFiltersShown()) end
  if npc then return end
  local ids = ns.trainerIds
  local ok, n = pcall(GetNumTrainerServices)
  n = ok and tonumber(ns.clean(n)) or 0
  local found = {}
  for i = 1, n do
    local ok2, name, status, _, level, rankText = pcall(GetTrainerServiceInfo, i)
    name, status, level, rankText = ns.clean(name), ns.clean(status), ns.clean(level), ns.clean(rankText)
    if ok2 and (status == "available" or status == "unavailable" or status == "used") then
      local hit = rankOfRow(i, ids, name, level, rankText)
      if hit then found[#found + 1] = hit end
    end
  end
  absorb(found, "t")
  if #found > 0 and allFiltersShown() then noteTrainingRead() end
end

-- Ist die eigene Wildtierausbildung gerade offen?
function ns.BeastTrainingOpen()
  if not trainerOpen() or atNpc() or not scanList().beast and not scanList().trainer then return false end
  local ok, n = pcall(GetNumTrainerServices)
  return ok and (tonumber(ns.clean(n)) or 0) > 0
end

-- Zeile eines Rangs in der offenen Wildtierausbildung: Index und Status, oder nil
function ns.TrainerIndex(a, r)
  if not trainerOpen() or atNpc() then return nil end
  local ok, n = pcall(GetNumTrainerServices)
  n = ok and tonumber(ns.clean(n)) or 0
  for i = 1, n do
    local ok2, name, status, _, level, rankText = pcall(GetTrainerServiceInfo, i)
    name, status, level, rankText = ns.clean(name), ns.clean(status), ns.clean(level), ns.clean(rankText)
    local hit = ok2 and rankOfRow(i, nil, name, level, rankText)
    if hit and hit.r == r then return i, status end
  end
  return nil
end

-- Filter des Fensters (#111): Spieler blenden „Verfügbar“, „Nicht verfügbar“ und „Bereits bekannt“ in jeder
-- Kombination aus; dann fehlen diese Zeilen in der Liste. Für einen Augenblick alle einblenden, lesen, und jeden
-- Filter genau so zurückstellen, wie er war. Ein TRAINER_SHOW, das dabei oder kurz danach kommt, ist keine neue
-- Öffnung (TOGGLE_QUIET). Das Einblenden lässt die Zeilen kurz springen; deshalb nur, solange die Lesung der Familie
-- in dieser Sitzung noch nicht bestätigt ist (meist zwei Öffnungen), danach nie mehr (Variante C).
local busy, toggledAt = false, nil
local TOGGLE_WAIT, TOGGLE_QUIET = 0.3, 1.0
local function readTrainerAll()
  if busy or not trainerOpen() then return end
  if ns.InCombat() then return end
  -- Tierausbilder: nur für die Erhebung, so gelesen, wie seine Filter stehen
  if atNpc() then
    readTrainer()
    return
  end
  local hidden = {}
  for _, kind in ipairs(FILTERS) do
    if not filterShown(kind) then hidden[#hidden + 1] = kind end
  end
  -- Variante C: Ist die Lesung dieser Familie in dieser Sitzung schon bestätigt, nicht mehr umschalten; gelesen wird
  -- die Liste, wie sie steht (für den Lernstand), die Erhebung zählt sie dann nicht
  local fam = ns.PetFamily and ns.PetFamily()
  local done = ns.SurveyReadingDone and ns.SurveyReadingDone(fam)
  if #hidden == 0 or done or not SetTrainerServiceTypeFilter then
    readTrainer()
    return
  end
  busy = true
  for _, kind in ipairs(hidden) do pcall(SetTrainerServiceTypeFilter, kind, true) end
  ns.After(TOGGLE_WAIT, function()
    ns.SafeCall("trainer", readTrainer)
    for _, kind in ipairs(hidden) do pcall(SetTrainerServiceTypeFilter, kind, false) end
    busy, toggledAt = false, GetTime and GetTime() or nil
  end)
end

-- ---- Gewählten Rang nach dem Öffnen der Wildtierausbildung anmelden ----
-- Lehren darf nur das Blizzard-Fenster selbst: BuyTrainerService ist für Addons gesperrt
-- (ADDON_ACTION_FORBIDDEN, im Spiel geprüft am 12.10.2026). Der Knopf „Wildtierausbildung öffnen“
-- merkt sich die gewählte Zeile, und nach dem Öffnen meldet das Addon sie über die API an.
-- Das Fenster zeigt diese Auswahl derzeit nicht an: Es führt seine Markierung in einem eigenen Feld
-- (ClassTrainerFrame.selectedService). Dieses Feld darf das Addon nicht setzen – dann gilt das
-- Fenster als „verunreinigt“ und sein eigener Knopf „Ausbilden“ wird gesperrt (ebenfalls geprüft).
-- Der API-Aufruf schadet nicht und greift, sobald das Fenster die Auswahl von dort liest.
local pendingSelect
local function clock() return GetTime and GetTime() or 0 end

function ns.NoteTrainerSelection(e)
  pendingSelect = (e and e.state == "ok") and { a = e.a, r = e.r, at = clock() } or nil
end

local function applySelection()
  local p = pendingSelect
  pendingSelect = nil
  if not p or clock() - p.at > 5 or not ns.BeastTrainingOpen() or not SelectTrainerService then return end
  local index = ns.TrainerIndex(p.a, p.r)
  if index then pcall(SelectTrainerService, index) end
end

ns.On("TRAINER_SHOW", function()
  -- beim eigenen Umschalten der Filter keine neue Öffnung (#111)
  if busy or (toggledAt and GetTime and GetTime() - toggledAt < TOGGLE_QUIET) then return end
  openedAs = nil
  pcall(decide)
  list.sig = nil   -- ein anderer Trainer, neu prüfen
  -- jede Öffnung zählt (#111): Die Erhebung nimmt eine Lesung erst, wenn zwei Öffnungen nacheinander dasselbe zeigen
  ns.trainerOpening = (ns.trainerOpening or 0) + 1
  -- mit Abstand lesen: Direkt nach dem Öffnen baut sich das Fenster noch auf
  ns.After(READ_AFTER, function() ns.SafeCall("trainer", readTrainerAll) end)
  -- erst nach dem Lesen: das schaltet kurz den Filter um und verschiebt dabei die Zeilen
  ns.After(SELECT_AFTER, function() ns.SafeCall("select", applySelection) end)
end)

ns.On("TRAINER_UPDATE", function()
  -- bis READ_AFTER nach dem Öffnen kann die Einordnung noch kippen (s. o.); readTrainerAll liest danach
  if busy or (shownAt and GetTime and GetTime() - shownAt < READ_AFTER) then return end
  readTrainer()
end)

-- ---- Quelle 2: die Systemnachricht „Ihr habt einen neuen Zauber erlernt: [Große Ausdauer].“ ----
-- Sie kommt beim Lernen selbst und trägt den Zauber als Link. Passt dessen ID zu einem Rang der
-- Daten, ist er eindeutig; sonst entscheidet der Rang im Namen des Links, wenn er einen trägt, und
-- zuletzt der Name allein (siehe ranksFromPet).
-- Passt die Nachricht auf einen der „erlernt“-Texte des Clients? Verglichen wird, was im Text
-- vor und nach dem Platzhalter %s steht. Kennt der Client die Texte nicht, zählt jede Nachricht.
local LEARN_TEXTS = { "ERR_LEARN_SPELL_S", "ERR_LEARN_ABILITY_S", "ERR_LEARN_PASSIVE_S" }
local function isLearnMessage(msg)
  local any = false
  for _, key in ipairs(LEARN_TEXTS) do
    local text = _G[key]
    if type(text) == "string" then
      any = true
      local before, after = text:match("^(.-)%%s(.*)$")
      if before and msg:sub(1, #before) == before and (after == "" or msg:sub(-#after) == after) then return true end
    end
  end
  return not any
end

-- Protokoll der letzten Lernmeldungen in den gespeicherten Daten (ForeverHunterPetsDB.learnLog):
-- was ankam und was daraus wurde. So lässt sich nachlesen, warum ein Rang nicht abgehakt wurde.
local function logLearn(how, text, result)
  if not ns.db then return end
  local log = ns.db.learnLog or {}
  ns.db.learnLog = log
  local combat = ns.InCombat() and " Kampf" or ""
  log[#log + 1] = ("%s %s%s | %s | %s"):format(date and date("%d.%m. %H:%M:%S") or "?", how, combat,
    tostring(text):gsub("|", "/"), result)
  while #log > 20 do table.remove(log, 1) end
end

-- Die ID im Link ist nicht die des Rangs aus den Daten: Der Jäger lernt einen eigenen Zauber
-- (im Spiel gesehen am 14.10.2026: Link 26185, Sturmangriff Rang 3 des Pets ist 26178). Es bleibt
-- der Name im Link, „[Sturmangriff]“ ohne Rang. Gemeint ist der Rang, den das aktive Pet schon
-- kann und der Jäger noch nicht – genau der Fall, in dem man einem gezähmten Tier etwas abschaut.
-- Kann das Pet keinen offenen Rang (etwa beim Tierausbilder in der Stadt), bleibt die Meldung ohne
-- Folge; den Rang bringt dann das nächste Öffnen der Wildtierausbildung.
-- Bei manchen Fähigkeiten trägt der Name im Link den Rang (im Spiel gesehen am 10.11.2026: „[Zwicken (Rang 1)]“,
-- Link 1264745, Zwicken Rang 1 des Pets ist 1264735); dann entscheidet die Zahl, siehe splitRank (#152).
local function ranksFromPet(a)
  local found = {}
  for _, r in ipairs(a.ranks) do
    if not ns.IsKnown(r) and ns.PetKnows(r) then found[#found + 1] = { a = a, r = r } end
  end
  return found
end

-- „Zwicken (Rang 1)“ → „Zwicken“, 1. Das Wort vor der Zahl wird nicht geprüft, so geht es in jeder Sprache
-- („Rank 1“). Ohne Klammer mit Zahl am Ende: nil.
local function splitRank(name)
  local base, num = name:match("^(.-) %(%D*(%d+)%)$")
  return base, tonumber(num)
end

ns.On("CHAT_MSG_SYSTEM", function(raw)
  if not ns.char or not isHunter() then return end
  local msg = ns.clean(raw)
  if type(msg) ~= "string" then
    -- geheimer Wert (Kampf, Instanz): nicht lesbar. Nur zählen, das Protokoll bliebe sonst nicht lange
    if ns.db then ns.db.learnUnreadable = (ns.db.learnUnreadable or 0) + 1 end
    return
  end
  if not msg:find("|Hspell:", 1, true) or not isLearnMessage(msg) then return end
  local found, how = {}, "Name"
  for id, name in msg:gmatch("|Hspell:(%d+)[^|]*|h%[(.-)%]|h") do
    local a, num = abilityByName(name), nil
    if not a then
      local base
      base, num = splitRank(name)
      a = base and abilityByName(base)
    end
    local hit = rankById(tonumber(id))
    local named
    if a and num then
      for _, r in ipairs(a.ranks) do
        if r.rank == num then named = { a = a, r = r } end
      end
    end
    -- die ID zählt nur, wenn sie zur genannten Fähigkeit gehört: die Zauber des Jägers haben eigene
    -- IDs, und eine davon könnte zufällig die eines anderen Rangs in den Daten sein
    if hit and hit.a == a then
      found[#found + 1], how = hit, "ID"
    elseif named then
      found[#found + 1], how = named, "Rang"
    elseif a then
      for _, f in ipairs(ranksFromPet(a)) do found[#found + 1] = f end
    end
  end
  logLearn("Chat", msg, #found > 0 and ("erkannt über " .. how .. ": " .. found[1].r.id) or "kein Rang erkannt")
  if #found > 0 then absorb(found, "t") end
end)

-- Pet gerufen, gewechselt oder etwas dazugelernt: die Ansichten zeigen, was das Pet kann, und zeichnen
-- neu. Mehrere Ereignisse in Folge ergeben einen Durchlauf.
local pending = false
local function redrawSoon()
  if pending or not isHunter() then return end
  pending = true
  ns.After(1, function()
    pending = false
    changed()
  end)
end
ns.On("UNIT_PET", function(unit) if ns.clean(unit) == "player" then redrawSoon() end end)
ns.On("SPELLS_CHANGED", redrawSoon)
ns.On("PLAYER_ENTERING_WORLD", redrawSoon)
