-- Forever Hunter Pets · Entdecken: was man selbst gefunden hat, je Tier und Zone (Meilenstein M2, Inkrement E1).
-- Konzept: docs/konzept/konzept.md (5 Die zwei Modi, 6 Status eines Tiers)
--
-- Status eines Tiers je NPC-ID und je Zone – jede Zone ist ein eigenes Jagdrevier:
--   „unknown“  noch nie gesehen
--   „track“    Fährte aufgenommen: in dieser Zone gesichtet (Ziel, Maus, Plakette)
--   „found“    gefunden: in dieser Zone aus etwa 10 m gesehen (eigene Fundort-Zelle)
--   „known“    studiert: in dieser Zone gefunden und selbst gezähmt oder mit Wildtierkunde betrachtet (ns.Studied,
--              #183), auch wenn es nichts lehrt
-- Was ein Tier lehrt, ist Wissen über die NPC-ID und gilt in allen Zonen. Ein Tier gehört nur zu Zonen, in
-- denen es einen echten Fundort hat (Daten oder Zelle) – eine Sichtung über eine Zonengrenze hinweg zählt dort
-- nicht. Gezählt wird bei Bedarf, nichts im Hintergrund.
--
-- Funde zählen je Charakter, auf Wunsch die des ganzen Kontos (#43); gesammelt und geteilt wird weiter
-- kontoweit. Neu gespeichert wird nur seenIn: je eigener Sichtung und Zähmung die Karte, auf der der Spieler
-- stand, ForeverHunterPetsDB.seenIn[npc] = "1431,1429" – lokal, nicht geteilt – und dasselbe je Charakter in
-- ForeverHunterPetsCharDB.seenIn. Ebenso lore[npc] = true für Tiere, die man mit Wildtierkunde betrachtet hat (#183).
local _, ns = ...
local D = ns.Data

-- ---- Wessen Funde zählen (#43) ----
-- Im Entdeckermodus die des Charakters (ForeverHunterPetsCharDB: seenIn, loc), mit der Unteroption „Funde meiner
-- anderen Charaktere zeigen“ (ns.char.shareFinds) die des Kontos; im Komplettmodus immer die des Kontos. Alle
-- Lesestellen für Fährten, eigene Zellen (Core/Places.lua) und eigene Zähmungen gehen über diese Weiche.
-- Die Jagderfolge fragen auch bei eingeschalteter Unteroption, was der Charakter allein geschafft hat (#184):
-- ns.OnlyOwnFinds(fn) ruft fn auf und zählt so lange nur dessen Funde.
local onlyOwn = false
local function accountFinds()
  if onlyOwn then return false end
  return not ns.Discovering() or (ns.char ~= nil and ns.char.shareFinds == true)
end
function ns.Finds()
  if accountFinds() then return ns.db end
  return ns.char
end

function ns.OnlyOwnFinds(fn)
  onlyOwn = true
  local ok, res = pcall(fn)
  onlyOwn = false
  if not ok then error(res, 0) end
  return res
end

-- Zählt die Zähmung als eigener Fund? Je Charakter nur die mit dessen Kürzel (Kürzel leer: noch nicht
-- zugeordnet, Core/Comm.lua ordnet sie beim Einloggen zu).
function ns.OwnTame(o)
  if not o.own then return false end
  return accountFinds() or o.rep == "" or o.rep == ns.MyRep()
end

-- ---- seenIn ----
local function noteIn(store, npc, m)
  store.seenIn = store.seenIn or {}
  local list = store.seenIn[npc]
  if not list then
    store.seenIn[npc] = m
    return true
  end
  for x in list:gmatch("%d+") do
    if x == m then return false end
  end
  store.seenIn[npc] = list .. "," .. m
  return true
end

-- Für das Konto und für den Charakter; true, wenn die Zone für das Konto neu dazukam
function ns.NoteSeenIn(npc, map)
  if not (ns.db and npc and map) then return false end
  if ns.Blocked(npc, map) then return false end   -- nicht zähmbar auf dieser Karte (#90)
  local m = tostring(map)
  if ns.char then noteIn(ns.char, npc, m) end
  return noteIn(ns.db, npc, m)
end

local function seenIn(npc, map)
  local finds = ns.Finds()
  local list = finds and finds.seenIn and finds.seenIn[npc]
  if not list then return false end
  local m = tostring(map)
  for x in list:gmatch("%d+") do
    if x == m then return true end
  end
  return false
end

-- ---- Wer lebt wo ----
-- Lebt das Tier in dieser Zone? Nur mit echtem Fundort: in den Daten oder als Zelle (eigene oder fremde). Eine
-- eigene Zähmung zählt über ihre Zelle, die sie seit dem 16.10.2026 immer speichert (Core/Observe.lua). Bis #285
-- zählte sie zusätzlich in jeder Zone aus seenIn, dann stand ein Tier auch dort, wo man es nur gesehen hatte.
function ns.LivesIn(npc, map)
  return (ns.ZoneCounts(npc, true)[map] or 0) > 0
end

-- Hat das Tier nirgends einen Fundort? Dann zählt seine Fährte in den Zonen, in denen man es gesehen hat
-- (Nutzer, 16.10.2026: sonst blieben Tiere, die man nur von weitem sah, unsichtbar). Sobald es irgendwo einen
-- Fundort hat, gilt wieder nur „wo es lebt“ – eine Fährte über eine Zonengrenze hinweg verschwindet dann.
local function nowhere(npc)
  return next(ns.ZoneCounts(npc, true)) == nil
end
local function trackOnly(npc, map)
  return seenIn(npc, map) and nowhere(npc)
end

-- Alle Tiere einer Zone: aus den Daten und aus Zellen (fremde ab der Schwelle). { [npc] = true }, oder
-- { [npc] = ns.CONF_SURE bzw. ns.CONF_UNSURE }, wenn das Tier nur durch fremde Zellen hier steht (#136)
function ns.BeastsIn(map)
  local out = {}
  for npc, zones in pairs(D.coords) do
    if zones[map] then out[npc] = true end
  end
  for npc, maps in pairs((ns.db and ns.db.loc) or {}) do
    if maps[map] and maps[map] ~= "" then out[npc] = true end
  end
  -- fremde Zellen erst ab der Schwelle je Tier und Karte (#103)
  for npc, maps in pairs((ns.db and ns.db.locIn) or {}) do
    if not out[npc] and maps[map] then out[npc] = ns.ForeignCellsOk(npc, map) end
  end
  for npc in pairs((ns.Finds() or {}).seenIn or {}) do
    if not out[npc] and trackOnly(npc, map) then out[npc] = true end
    -- selbst in dieser Zone gesehen: dann ist der Fundort nicht mehr nur unsicher (#136)
    if out[npc] == ns.CONF_UNSURE and seenIn(npc, map) then out[npc] = true end
  end
  return out
end

-- ---- Besondere Tiere (#300) ----
-- Tiere, die in „Gebiet“ eine eigene Gruppe bilden: { [npc] = "rare", "few" oder "elite" }, in dieser Reihenfolge.
--   "rare": Einstufung Rar oder Rar-Elite, immer und überall, auch mit vielen Fundorten (manche wandern weit umher)
--   "few":  höchstens SPECIAL_SPOTS bekannte Fundorte, oder bis CLOSE_SPOTS, wenn alle in ein Feld von CLOSE_FIELD
--           Zellen Kantenlänge passen (eine Zelle = 2 % der Karte): Verschiedene Melder treffen dasselbe Tier leicht in
--           benachbarten Zellen (Maintainer beim Test, 22.12.2026). Nur in einem erkundeten
--           Gebiet. Das trifft Einzelgänger und
--           Tiere, die nur durch eine Quest erscheinen; ob es eine Quest ist, weiß das Addon nicht.
--   "elite": Einstufung Elite oder Boss, auch mit vielen Fundorten: Wer einen Drachen trägt, ist besonders (Maintainer,
--           22.12.2026, Ulmpfote). Nicht in Instanzen, dort ist fast jedes Tier Elite.
-- Erkundet ist ein Gebiet, wenn der Median der Fundorte seiner Tiere mindestens EXPLORED_MEDIAN ist. Sonst hätte in
-- einem dünn belegten Gebiet fast jedes Tier „wenige“ Fundorte; Instanzen (eine einzige Zelle) fallen so von selbst
-- heraus. Alles zur Laufzeit aus Stammdaten und Geteiltem, nichts wird gepflegt oder gespeichert.
-- beasts: Tiere der Zone, falls schon gelesen (ns.BeastsIn).
local SPECIAL_SPOTS, EXPLORED_MEDIAN = 2, 8
local CLOSE_SPOTS, CLOSE_FIELD = 4, 3

function ns.SpecialBeasts(map, beasts)
  local out, spots, field, sorted = {}, {}, {}, {}
  for npc in pairs(beasts or ns.BeastsIn(map)) do
    local n, f = ns.KnownSpots(npc, map)
    spots[npc], field[npc] = n, f
    sorted[#sorted + 1] = n
  end
  table.sort(sorted)
  local explored = #sorted > 0 and sorted[math.floor(#sorted / 2) + 1] >= EXPLORED_MEDIAN
  local instance = ns.IsInstanceZone and ns.IsInstanceZone(map)
  for npc, n in pairs(spots) do
    local b = ns.BeastInfo(npc) or {}
    if ns.IsRare(b) then
      out[npc] = "rare"
    elseif explored and (n <= SPECIAL_SPOTS or (n <= CLOSE_SPOTS and field[npc] <= CLOSE_FIELD)) then
      out[npc] = "few"
    elseif not instance and ns.ClassWord(b.cls) then
      out[npc] = "elite"
    end
  end
  return out
end

-- Zonen, in denen es überhaupt Tiere gibt (Daten und Zellen), sortiert nach Namen
function ns.DiscoverZones()
  local set = {}
  for _, zones in pairs(D.coords) do
    for map in pairs(zones) do set[map] = true end
  end
  for _, maps in pairs((ns.db and ns.db.loc) or {}) do
    for map, cells in pairs(maps) do if cells ~= "" then set[map] = true end end
  end
  for npc, maps in pairs((ns.db and ns.db.locIn) or {}) do
    for map in pairs(maps) do
      if not set[map] and ns.ForeignCellsOk(npc, map) then set[map] = true end
    end
  end
  for npc, list in pairs((ns.Finds() or {}).seenIn or {}) do
    if nowhere(npc) then
      for x in list:gmatch("%d+") do set[tonumber(x)] = true end
    end
  end
  local out, key = {}, {}
  for map in pairs(set) do
    local name = ns.ZoneName(map)
    out[#out + 1], key[map] = map, ns.W and ns.W.SortKey(name) or name   -- „Dämmerwald“ vor „Dun Morogh“
  end
  table.sort(out, function(x, y)
    if key[x] ~= key[y] then return key[x] < key[y] end
    return x < y
  end)
  return out
end

-- ---- Eigene Funde ----
local function ownCells(npc, map)
  local finds = ns.Finds()
  local cells = finds and finds.loc and finds.loc[npc] and finds.loc[npc][map]
  return cells and #cells / 2 or 0
end

-- Hat der Charakter das Tier studiert? Selbst gezähmt (je nach „Funde anderer Charaktere“ auch ein anderer Charakter
-- des Kontos, ns.OwnTame) oder mit Wildtierkunde betrachtet (#183, lore in ns.Finds(), Core/Observe.lua). Hängt an
-- der NPC-ID, nicht an der Zone: Was ein Tier lehrt, gilt überall (#169). Der Status je Zone („known“) braucht dazu
-- noch den eigenen Fund in dieser Zone.
function ns.Studied(npc)
  local finds = ns.Finds()
  if finds and finds.lore and finds.lore[npc] then return true end
  for _, o in ipairs(ns.ObservationsOf(npc)) do
    if ns.OwnTame(o) then return true end
  end
  return false
end

-- Status in einer Zone (siehe oben)
function ns.BeastStatus(npc, map)
  if not ns.LivesIn(npc, map) then
    return trackOnly(npc, map) and "track" or "unknown"
  end
  -- Gefunden (und damit auch studiert) ist ein Tier in einer Zone nur mit einer eigenen Zelle dort. Seit dem
  -- 16.10.2026 speichert jede Zähmung eine; eine Zähmung anderswo und eine Fährte hier reichen nicht (#170: sonst
  -- stand „Tier studiert“ mit allen Fundorten in jeder Zone, in der man das Tier nur von Weitem sah).
  if ownCells(npc, map) > 0 then
    return ns.Studied(npc) and "known" or "found"
  end
  if seenIn(npc, map) then return "track" end
  return "unknown"
end

-- ---- Name einer Fährte ----
-- Von weitem (über etwa 28 m) speichert die Sichtung nichts, die Fährte aber schon. Damit so ein Tier nicht
-- „Unbekanntes Tier (#833)“ heißt, merkt sich das Addon Name und Familie dazu: lokal, nicht geteilt,
-- ForeverHunterPetsDB.trackNames[npc] = „Familie;Name“ in Client-Sprache. Die eigene Sichtung geht vor; sobald
-- es eine gibt, fällt der Eintrag weg. Eine fremde verdrängt ihn nicht (#47).
function ns.NoteTrackName(npc, fam, name)
  if not (ns.db and npc) then return end
  local names = ns.db.trackNames
  if ns.SeenName and select(2, ns.SeenName(npc)) then
    if names then names[npc] = nil end
    return
  end
  if type(name) ~= "string" or name == "" or name:find("[;|]") or #name > 60 then return end
  ns.db.trackNames = names or {}
  ns.db.trackNames[npc] = (tonumber(fam) or 0) .. ";" .. name
end

-- Name und Familie aus trackNames, oder nil
function ns.TrackName(npc)
  local v = ns.db and ns.db.trackNames and ns.db.trackNames[npc]
  if type(v) ~= "string" then return nil end
  local fam, name = v:match("^(%d+);(.+)$")
  fam = tonumber(fam)
  return name, fam ~= 0 and fam or nil
end

-- ---- Fährte aufnehmen (E7) ----
-- Aufgerufen von der Sichtung und vom Tooltip, je nachdem, wer zuerst dran ist. Die Witterung an der Minikarte gibt
-- es seit #261 nicht mehr: Der Client liefert den Text der Spur-Pins geheim (#257). Eine eigene
-- Meldung „eben aufgenommen“ gibt es nicht mehr: Der Status heißt selbst „Fährte aufgenommen“ (17.10.2026).
function ns.NoteTrack(npc, map)
  ns.NoteSeenIn(npc, map)
end

-- ---- Texte, überall gleich (Reiter „Gebiet“, Tier-Tooltip) ----
-- Status-Tags des Entdeckermodus (Nutzer, 17.10.2026; seit #171 „Noch nie gesehen“ und „Tier studiert“, vorher
-- „? unentdeckt“ und „Fähigkeiten bekannt“): „Noch nie gesehen“, „Fährte aufgenommen“, „Tier gefunden“, „Tier
-- studiert“ – Jäger-Sprache, ohne Icon. Im Komplettmodus gibt es keinen Status: Dort zählt nicht, was der Spieler
-- selbst gesehen hat, sondern was überhaupt bekannt ist (docs/konzept/entscheidungen.md).
local STATUS_WORD = { unknown = "never seen", track = "tracked", found = "beast found", known = "beast studied" }
function ns.StatusWord(st)
  return STATUS_WORD[st] and ns.L[STATUS_WORD[st]] or nil
end
-- Tag des Tiers in dieser Zone; nil im Komplettmodus und bei „Noch nie gesehen“ (der Tier-Tooltip zeigt dann keine
-- Status-Zeile, #186)
function ns.StatusText(npc, map)
  if not ns.Discovering() then return nil end
  local st = ns.BeastStatus(npc, map)
  if st == "unknown" then return nil end
  return ns.StatusWord(st)
end

-- „Keine Daten“ mit rotem X davor (#172): ein Baustein für jede Stelle, an der niemand weiß, was ein Tier
-- lehrt oder welches Tier einen Rang lehrt (Reiter „Fähigkeiten“ und „Gebiet“, beide Modi). Das X unterscheidet
-- sich in der Form vom Fragezeichen bei „Noch nie gesehen“ (#171), und es steht kein „?“ davor; so hält es
-- niemand für einen Status. Vorher „? unbekannt“ bzw. „? unklar“. Überall derselbe Text (Maintainer, 13.11.2026):
-- Zuerst hieß es „Keine Daten bekannt“, das schnitt die Zeile im Reiter „Gebiet“ ab.
local NO_DATA_ICON = "Interface\\RAIDFRAME\\ReadyCheck-NotReady"
function ns.NoData(text)
  return ("|T%s:14:14|t "):format(NO_DATA_ICON) .. (text or ns.L["No data"])
end

-- Entdeckermodus, „Tier gefunden“ und noch nicht studiert (#173): nur *ob* das Tier etwas lehrt, *was*, bleibt dem
-- Zähmen. Grundlage sind die kompletten Daten mit denselben Einstellungen zur Belegung (ns.TeachInfo(npc, false)).
-- „lehrt etwas“ (auch ein Tier nur mit Angriffstempo, passend zum Zähler und zu dem, was nach dem Studieren dasteht;
-- Maintainer, 13.11.2026), „lehrt nichts“ oder „Keine Daten“. Sind alle Angaben unsicher, trägt „lehrt
-- etwas“ das „?“ bzw. „!“ der sichersten, wie „lehrt nichts?“ (#136).
-- Zweiter Wert: "something", "nothing" oder "none" (der Tier-Tooltip blendet „lehrt nichts“ nach der Einstellung aus).
function ns.TeachSummary(npc)
  local L = ns.L
  local info = ns.TeachInfo(npc, false)
  if not info then return ns.NoData(), "none" end
  if #info == 0 then return L["teaches nothing"] .. ns.ConfMark(info.conf), "nothing" end
  local best = ns.CONF_REFUTED
  for _, e in ipairs(info) do
    if e.conf < best then best = e.conf end
  end
  return L["teaches something"] .. ns.ConfMark(best), "something"
end

-- „Keine Daten“, „lehrt nichts“ oder „lehrt“ mit den Icons der Fähigkeiten, ohne Rang (Wunsch des Nutzers: so
-- passt die Zeile auch bei mehreren Fähigkeiten; Namen und Ränge stehen im Tooltip der Zeile im Reiter).
-- Nicht Belegtes trägt hinter dem Icon dasselbe „?“ bzw. „!“ wie im Tooltip (#40).
-- st: Status des Tiers in der Zone (ns.BeastStatus). Entdeckermodus (#173): ein studiertes Tier zeigt seine Lehre in
-- jedem Status (sie hängt an der NPC-ID), sonst „Tier gefunden“ nur ob es etwas lehrt (ns.TeachSummary) und
-- Fährte und „Noch nie gesehen“ nichts (nil; bis #173 „? unklar“).
function ns.TeachText(npc, st)
  local L = ns.L
  local discover = ns.Discovering()
  if discover and not ns.Studied(npc) then
    if st == "found" then return (ns.TeachSummary(npc)) end
    return nil
  end
  local info = ns.TeachInfo(npc, discover)
  if not info then return ns.NoData() end
  if #info == 0 then return L["teaches nothing"] .. ns.ConfMark(info.conf) end
  local parts = {}
  for _, e in ipairs(info) do
    parts[#parts + 1] = ("|T%s:14:14|t"):format(ns.AbilityIcon(e.a)) .. ns.ConfMark(e.conf)
  end
  return (L["teaches %s"]):format(table.concat(parts, " "))
end

-- ---- Hinweise: was als Nächstes zu tun ist (#175) ----
-- Jede Stufe sagt im Reiter „Gebiet“ selbst, wie es weitergeht: ganze Sätze im Tooltip der Zeile (ns.StatusHint)
-- und auf der Karte, solange sie für das Tier keinen Fundort zeigt (ns.MapHint). Nur im Entdeckermodus; eine
-- bewusste Ausnahme von „knapp“ (Grundsatz 7, Rückmeldungen der Spieler, #186). Der Tier-Tooltip in der Welt bleibt
-- ohne. Die Namen der Jägerzauber kommen vom Client, damit sie in jeder Sprache stimmen; fehlt einer, steht der
-- übersetzte Name aus Locales/ da. Der Satz bei „Noch nie gesehen“ sagt, was eine Fährte bringt, und nennt die
-- Jägerzauber so, wie sie helfen (#261): die beiden Fernsichten aus großer Entfernung, „Wildtiere aufspüren“ nur
-- noch, wo Tiere sind – seit die Witterung entfernt ist, gibt es selbst keine Fährte mehr.
local HUNTER_SPELLS = { { 1002, "Eyes of the Beast" }, { 6197, "Eagle Eye" }, { 1494, "Track Beasts" } }
local function hunterSpell(i)
  local id, name = HUNTER_SPELLS[i][1], HUNTER_SPELLS[i][2]
  if C_Spell and C_Spell.GetSpellName then
    local ok, v = pcall(C_Spell.GetSpellName, id)
    v = ok and ns.clean(v) or nil
    if type(v) == "string" and v ~= "" then return v end
  end
  return ns.L[name]
end

-- Satz für den Tooltip der Zeile; nil im Komplettmodus und bei „Tier studiert“ (dort steht die Lehre).
-- „Tier gefunden“ nennt neben dem Zähmen Wildtierkunde (#183), außer wenn noch niemand weiß, was das Tier lehrt:
-- Wildtierkunde zeigt nur Bekanntes, dann bleibt es beim Zähmen. Ebenso bei „Tier studiert“ ohne bekannte Lehre: Das
-- geht seit Wildtierkunde ohne Zähmung, und dann hilft nur noch das Zähmen.
function ns.StatusHint(st, zone, npc)
  if not ns.Discovering() then return nil end
  local L = ns.L
  -- in einer Instanz sind Name und NPC-ID am Ziel geheim: kein Anvisieren, keine Fährte, nur Zähmen (#231)
  if st == "unknown" and ns.IsInstanceZone and ns.IsInstanceZone(zone) then
    return L["In instances, beasts only become known by taming them."]
  end
  if st == "unknown" then
    return (L["Target it, hover over it or see its nameplate to pick up its trail. “%s” and “%s” help from far away, and “%s” shows you on the minimap where beasts are."])
      :format(hunterSpell(1), hunterSpell(2), hunterSpell(3))
  elseif st == "track" then
    -- derselbe Satz, auch wenn die Lehre aus einer anderen Zone schon bekannt ist
    return L["You need to get closer to find it. Then you can tell whether it might teach you something."]
  elseif st == "found" then
    if npc and not ns.TeachInfo(npc, false) then return L["Tame it to find out its abilities."] end
    return (L["Tame it or look at it with “%s” to find out what it teaches you."]):format(ns.BeastLoreName())
  elseif st == "known" and npc and not ns.TeachInfo(npc, false) then
    return L["Tame it to find out its abilities."]
  end
  return nil
end

-- Besondere Tiere (#300): kurzer Satz, was an einem noch nie gesehenen Tier besonders ist. why aus
-- ns.SpecialBeasts. Nicht in Instanzen: Dort hilft nur Zähmen, und das sagt schon ns.StatusHint.
function ns.SpecialHint(why, zone)
  if not why or not ns.Discovering() or (ns.IsInstanceZone and ns.IsInstanceZone(zone)) then return nil end
  if why == "elite" then return ns.L["It is stronger than other beasts."] end
  return why == "rare" and ns.L["It rarely shows itself."] or ns.L["Seen in only a few places."]
end

-- Satz für die Karte, solange sie für das Tier keinen Fundort zeigt; nil im Komplettmodus und ab „Tier gefunden“
-- (dann stehen die eigenen Fundorte da). Bei „Noch nie gesehen“ ohne Namen: Der Name verriete, was die Liste verbirgt.
-- Bei besonderen Tieren (why, #300) sagt er, dass die Suche dauern kann; „vielleicht“, weil das Addon Quest-Tiere
-- nicht als solche erkennt.
function ns.MapHint(st, npc, why)
  if not ns.Discovering() then return nil end
  local L = ns.L
  if st == "unknown" and why == "rare" then
    return L["Somewhere in this zone this rare beast lives. It rarely shows itself, so keep looking out for it."]
  elseif st == "unknown" and why == "elite" then
    return L["Somewhere in this zone this strong beast lives. Be careful, it is stronger than others."]
  elseif st == "unknown" and why then
    return L["This beast has been seen in only a few places. Perhaps it appears rarely or only through a quest."]
  elseif st == "unknown" then
    return L["Somewhere in this zone this beast is hiding. You have just never seen it."]
  elseif st == "track" then
    return (L["You have already picked up the trail of %s, but you can only tell where exactly it lives once you get closer."])
      :format(ns.BeastName(npc))
  end
  return nil
end

-- ---- Was ein Tier lehrt ----
-- Rang zu einer Zauber-ID für alles, was man von Tieren lernt, auch Angriffstempo. Bewusst getrennt vom Index
-- in Core/Observe.lua (#67): Der nimmt nur Lernbares und führt das Tempo eigens (traitIndex, #189).
local bySpell
ns.OnAbilitiesChanged(function() bySpell = nil end)
local function spellIndex()
  if bySpell then return bySpell end
  bySpell = {}
  for _, a in ipairs(D.abilities) do
    if a.source == "tame" then
      for _, r in ipairs(a.ranks) do
        if r.id > 0 then bySpell[r.id] = { a = a, r = r } end
      end
    end
  end
  return bySpell
end

local function addSeen(out, have, a, r)
  if not have[r] then
    have[r] = true
    out[#out + 1] = { a = a, r = r }
  end
end

-- Was eine Zähmung zeigte: Ränge und Angriffstempo aus dem Zauberbuch (das gemessene Tempo zählt nicht, #189)
local function fromObservation(o, out, have)
  local idx = spellIndex()
  for id in pairs(o.spells) do
    local x = idx[id]
    if x then addSeen(out, have, x.a, x.r) end
  end
end

-- Was das Tier lehrt: nil = unklar (keine Zähmung, keine Angabe); sonst { { a, r, conf }, … }, leer = lehrt nichts
-- (dann info.conf = ns.CONF_UNSURE, wenn das nur 2 fremde Melder sagen, #136).
-- Grundlage sind die kompletten Daten: Stammdaten, eigene Zähmungen und fremde; wie im Tooltip nur, was die
-- Einstellungen zeigen; Fremdes gilt erst ab ns.FOREIGN_SURE Meldern (ns.Observed), auch „lehrt nichts“ (#40, vorher
-- reichte eine einzige fremde Zähmung).
-- discover = true (Entdeckermodus): nil, solange das Tier nicht studiert ist (ns.Studied), danach dieselben
-- kompletten Daten (#169: dieselben Daten wie im Komplettmodus, nur das Wann ist anders; bis 1.2.0 nur die eigene
-- Zähmung, dann fehlten etwa Ränge, die das Tier erst auf höherer Stufe mitbringt).
-- Zweiter Wert: Gibt es Angaben unter der Schwelle, gezeigt oder nicht? Dann braucht es noch Belege
-- (Hinweiszeile im Tooltip, #40).
function ns.TeachInfo(npc, discover)
  if discover and not ns.Studied(npc) then return nil, false end
  local out, have, clear, unsure = {}, {}, false, false
  local function add(a, r, conf)
    local e = have[r]
    if not e then
      e = { a = a, r = r, conf = conf }
      have[r] = e
      out[#out + 1] = e
    elseif conf < e.conf then
      e.conf = conf
    end
  end
  local empty, nEmpty = {}, 0   -- fremde Melder, deren Zähmung keinen Rang zeigte
  local pending = {}            -- Ränge aus fremden Zähmungen unter der Schwelle (#144)
  for _, o in ipairs(ns.ObservationsOf(npc)) do
    local seen = {}
    fromObservation(o, seen, {})
    if ns.OwnTame(o) then
      clear = true
      for _, e in ipairs(seen) do add(e.a, e.r, ns.CONF_SURE) end
    else
      -- mit einem unbekannten Zauber zeigte sie vielleicht doch etwas (#114)
      if #seen == 0 and not empty[o.rep] and not ns.HasUnknownSpell(o) then
        empty[o.rep] = true
        nEmpty = nEmpty + 1
      end
      for _, e in ipairs(seen) do
        local v = ns.Observed(npc, e.a, e.r)
        if v == "seen" then
          clear = true
          add(e.a, e.r, ns.CONF_SURE)
        elseif v == nil or v == "unsure" then
          -- wie im Tooltip erst ab ns.FOREIGN_SURE Meldern belegt; unsichere kommen über die Daten unten. Noch
          -- nicht unklar: Belegen die Daten den Rang schon, bestätigt die Meldung nur (#144, Stammdaten dominieren)
          pending[e.r] = true
        end
      end
    end
  end
  -- Daten mit wirksamer Belegung; nur, was die Einstellungen zeigen; Widerlegtes nie
  for _, e in ipairs(ns.AllBeastTeaches(npc) or {}) do
    if e.conf == ns.CONF_UNSURE or e.conf == ns.CONF_NONE then unsure = true end
    if ns.ShowConf(e.conf) then
      clear = true
      add(e.a, e.r, e.conf)
    end
  end
  -- fremde Ränge unter der Schwelle: unklar nur, wenn sie nicht schon belegt dastehen (#144)
  for r in pairs(pending) do
    if not (have[r] and have[r].conf == ns.CONF_SURE) then unsure = true end
  end
  -- „lehrt nichts“ aus fremden Zähmungen: belegt ab ns.FOREIGN_SURE, ab ns.FOREIGN_UNSURE unsicher und nur mit dem
  -- Schalter, dann als „lehrt nichts?“ (out.conf, #136)
  if nEmpty > 0 then
    local conf = ns.ForeignConf(empty, nEmpty)
    if conf == ns.CONF_SURE then
      clear = true
    elseif not clear then
      unsure = true
      if ns.ForeignShown(conf) then clear = true; out.conf = conf end
    end
  end
  if not clear then return nil, unsure end
  table.sort(out, function(x, y)
    local nx, ny = ns.AbilityName(x.a), ns.AbilityName(y.a)
    if nx ~= ny then return nx < ny end
    return (x.r.rank or 0) < (y.r.rank or 0)
  end)
  return out, unsure
end

-- ---- Fortschritt einer Zone ----
-- { beasts, beastsKnown, track, found, known, teachers, teachersKnown, ranks, ranksFound, cells, points }
-- Y aus allem, was bekannt ist (Daten, Zellen, Zähmungen, Fährten). Ränge: nur die, die ein Lehrtier der Zone
-- lehrt; Tierausbilder und Ränge ohne Lehrtier zählen nicht. beastsKnown ist X des Zählers „Tiere“, je Modus:
--   Entdeckermodus: X aus eigenen Funden – beastsKnown = gefunden oder studiert (ab „Tier gefunden“, #176; bis dahin
--                   nur „Tier studiert“, Nutzer, 17.10.2026), teachersKnown = studierte Lehrtiere, ranksFound = Ränge,
--                   die ein studiertes Tier der Zone nach den kompletten Daten lehrt (#169). Die Fährte zählt nirgends.
--   Komplettmodus:  X aus allem, was gezeigt wird (ns.TeachInfo, #40) – beastsKnown = irgendwer weiß, was es
--                   lehrt (Daten oder Zähmung); Lehrtiere und Ränge sind damit alle bekannt (X = Y). Was die
--                   Einstellungen ausblenden, zählt weder in X noch in Y.
-- track, found und known zählen die Status je Tier (für /fhp gebiet), points alle Fundorte der Zone, shown die, die
-- die Karte zeigt (Entdeckermodus: studierte Tiere alle, sonst die eigenen Zellen, #170).
function ns.ZoneProgress(map)
  local discover = ns.Discovering()
  local p = { beasts = 0, beastsKnown = 0, track = 0, found = 0, known = 0, teachers = 0, teachersKnown = 0,
    ranks = 0, ranksFound = 0, cells = 0, points = 0, shown = 0,
    special = 0, specialKnown = 0 }   -- besondere Tiere (#300), Teil von beasts und beastsKnown
  p.specialOf = ns.SpecialBeasts(map)
  local teaches = {}   -- npc → { [r] = Belegung }
  local info = {}      -- npc → ns.TeachInfo(npc, false) (Komplettmodus)
  local abilityOf, order = {}, {}   -- Rang → Fähigkeit und Platz in den Daten, für die Kacheln (#19)
  for i, a in ipairs(D.abilities) do
    for _, x in ipairs(a.ranks) do abilityOf[x], order[x] = a, i end
  end
  if discover then
    -- Grundgerüst aus den Daten, egal wie belegt (Widerlegtes nie)
    for _, a in ipairs(D.abilities) do
      if a.source == "tame" then
        for _, t in ipairs(a.teach) do
          local r
          for _, x in ipairs(a.ranks) do if x.rank == t[2] then r = x end end
          if r and (t[3] or 1) < ns.CONF_REFUTED then
            teaches[t[1]] = teaches[t[1]] or {}
            teaches[t[1]][r] = ns.CONF_SURE
          end
        end
      end
    end
    -- Zähmungen (eigene und geteilte) zeigen Lehrtiere auch bei Tieren, die (noch) nicht in den Daten stehen
    for npc in pairs(ns.BeastsIn(map)) do
      for _, o in ipairs(ns.ObservationsOf(npc)) do
        local out = {}
        fromObservation(o, out, {})
        for _, e in ipairs(out) do
          if e.a.source == "tame" then
            teaches[npc] = teaches[npc] or {}
            teaches[npc][e.r] = ns.CONF_SURE
          end
        end
      end
    end
  else
    -- nur, was gezeigt wird, mit Belegung, wie Liste und Tooltip
    for npc in pairs(ns.BeastsIn(map)) do
      info[npc] = ns.TeachInfo(npc, false)
      for _, e in ipairs(info[npc] or {}) do
        if e.a.source == "tame" then
          teaches[npc] = teaches[npc] or {}
          teaches[npc][e.r] = e.conf
        end
      end
    end
  end
  local ranksAll, ranksFound, rankConf = {}, {}, {}
  -- Kacheln im Reiter „Gebiet“ (#19): je Lehrtier und je Rang, ob man es kennt. Feste Reihenfolge (NPC-ID,
  -- Fähigkeit und Rang), damit eine Kachel beim Entdecken an ihrem Platz bleibt und sich nur umdreht.
  p.teacherList, p.rankList = {}, {}
  local teachersOf = {}
  for npc in pairs(ns.BeastsIn(map)) do
    p.beasts = p.beasts + 1
    local st = ns.BeastStatus(npc, map)
    if p[st] then p[st] = p[st] + 1 end
    local counts
    if discover then counts = st == "found" or st == "known" else counts = info[npc] ~= nil end
    if counts then p.beastsKnown = p.beastsKnown + 1 end
    if p.specialOf[npc] then
      p.special = p.special + 1
      if counts then p.specialKnown = p.specialKnown + 1 end
    end
    p.cells = p.cells + ownCells(npc, map)
    local points = ns.ZoneCounts(npc, true)[map] or 0
    p.points = p.points + points
    -- so viele, wie die Karte für das Tier zeigt (ns.Coords): studiert alle, sonst die eigenen (#170)
    p.shown = p.shown + ((not discover or st == "known") and points or ownCells(npc, map))
    if teaches[npc] then
      p.teachers = p.teachers + 1
      local known = not discover or st == "known"
      if known then p.teachersKnown = p.teachersKnown + 1 end
      p.teacherList[#p.teacherList + 1] = { npc = npc, known = known }
      for r, conf in pairs(teaches[npc]) do
        ranksAll[r] = true
        -- beste Belegung über die Lehrtiere der Zone: Zeichen im Tooltip der Rang-Kachel (#40)
        rankConf[r] = math.min(rankConf[r] or conf, conf)
        -- erkannte Lehrtiere je Rang: Ziel für den Klick auf eine Rang-Kachel, wenn ns.Teachers keins nennt
        if known then
          teachersOf[r] = teachersOf[r] or {}
          table.insert(teachersOf[r], npc)
        end
        if not discover then
          ranksFound[r] = true
        elseif st == "known" then
          -- studiert: die kompletten Daten nennen diesen Rang (#169, bis 1.2.0 nur die eigene Zähmung)
          for _, e in ipairs(ns.TeachInfo(npc, true) or {}) do
            if e.r == r then ranksFound[r] = true end
          end
        end
      end
    end
  end
  for _ in pairs(ranksAll) do p.ranks = p.ranks + 1 end
  for _ in pairs(ranksFound) do p.ranksFound = p.ranksFound + 1 end
  for r in pairs(ranksAll) do
    local npcs = teachersOf[r] or {}
    table.sort(npcs)
    p.rankList[#p.rankList + 1] = { a = abilityOf[r], r = r, found = ranksFound[r] == true, npcs = npcs,
      conf = rankConf[r] }
  end
  table.sort(p.teacherList, function(x, y) return x.npc < y.npc end)
  table.sort(p.rankList, function(x, y)
    local ox, oy = order[x.r] or 0, order[y.r] or 0
    if ox ~= oy then return ox < oy end
    return (x.r.rank or 0) < (y.r.rank or 0)
  end)
  return p
end

-- ---- Stand über alle Zonen (#180) ----
-- Je Zone die gefundenen Tiere (gefunden und studiert, wie X des Zählers „Tiere“, #176) und alle Tiere, dazu die
-- Summe: { [map] = { found = 3, beasts = 12 } }, { found = 37, beasts = 134 }. Ein Tier, das in mehreren Zonen lebt,
-- zählt in jeder Zone; in der Summe einmal, gefunden, sobald es in irgendeiner Zone gefunden ist. Bewusst nicht
-- ns.ZoneProgress je Zone: Das rechnet auch Lehrtiere, Ränge und Kacheln und wäre für alle Zonen zu viel. Gezählt
-- wird nur beim Zeichnen (Reiter „Gebiet“, Jägerrang), nie im Hintergrund. Die Summe ist auch die Grundlage des
-- Jägerrangs (#181). zones: Liste der Zonen, sonst ns.DiscoverZones().
function ns.ZoneTallies(zones)
  local out, all, found = {}, {}, {}
  for _, map in ipairs(zones or ns.DiscoverZones()) do
    local t = { found = 0, beasts = 0 }
    for npc in pairs(ns.BeastsIn(map)) do
      t.beasts = t.beasts + 1
      all[npc] = true
      local st = ns.BeastStatus(npc, map)
      if st == "found" or st == "known" then
        t.found = t.found + 1
        found[npc] = true
      end
    end
    out[map] = t
  end
  local total = { found = 0, beasts = 0 }
  for _ in pairs(all) do total.beasts = total.beasts + 1 end
  for _ in pairs(found) do total.found = total.found + 1 end
  return out, total
end

-- ---- Jägerrang (#181) ----
-- Ein Titel nach den gefundenen Tieren über alle Zonen, derselben Summe wie die Gesamtzeile der Zonenauswahl
-- (ns.ZoneTallies, #180), damit Rang und Zeile nie auseinanderlaufen. Feste Zahlen statt Anteile: Neue Stammdaten und
-- Funde anderer machen Y größer, mit Anteilen verlöre man einen Rang wieder. Nur im Entdeckermodus, nur lokal, immer
-- gerechnet, nie gespeichert oder geteilt. Jeder Rang außer dem ersten ist zugleich ein Jagderfolg (id, points, #184);
-- mit ihnen kamen am 26.12.2026 höhere Schwellen (vorher 20, 60, 120) und der Großwildjäger. id ändert sich nie.
local HUNTER_RANKS = {
  { at = 0, name = "Tracker" },
  { at = 30, name = "Stalker", id = "stalker", points = 1 },
  { at = 75, name = "Warden", id = "warden", points = 1 },
  { at = 150, name = "Big Game Hunter", id = "biggame", points = 3 },
  { at = 250, name = "Master of the Wild", id = "master", points = 5 },
}
ns.HUNTER_RANKS = HUNTER_RANKS
-- Rang zu so vielen gefundenen Tieren und der nächste (nil beim höchsten): je { at = Schwelle, name = Schlüssel in L }
function ns.HunterRank(found)
  local i = 1
  while HUNTER_RANKS[i + 1] and (found or 0) >= HUNTER_RANKS[i + 1].at do i = i + 1 end
  return HUNTER_RANKS[i], HUNTER_RANKS[i + 1]
end

-- /fhp gebiet: Fortschritt der aktuellen Zone im Chat, für Spieler (übersetzt seit #63)
function ns.DiscoverStatus()
  local L = ns.L
  local map = ns.CellHere and ns.CellHere()
  if not map then ns.Print(L["No map for this location."]); return end
  local p = ns.ZoneProgress(map)
  local discovering = ns.Discovering()
  ns.Print((L["%s (%s): beasts %d of %d %s (%d trails, %d found, %d studied) · teaching beasts %d of %d · ranks %d of %d · %d own cells"])
    :format(ns.ZoneName(map), discovering and L["explorer"] or L["complete"], p.beastsKnown, p.beasts,
      discovering and L["found"] or L["known"], p.track, p.found, p.known, p.teachersKnown, p.teachers, p.ranksFound,
      p.ranks, p.cells))
  local owner = ns.db and ns.db.discoverOwner
  ns.Print((L["Finds: %s · this character %s · earlier finds %s"]):format(
    ns.Finds() == ns.db and L["account"] or L["character"], ns.MyRep() or "?",
    owner == nil and L["not taken over yet"] or owner == "" and L["there were none"]
      or (L["taken over by %s%s"]):format(owner, owner == ns.MyRep() and L[" (this character)"] or "")))
end

-- ---- Bisherige Funde übernehmen (#43) ----
-- Fährten und Zellen bis 0.10.0 liegen nur im Konto, ohne Charakter. Sie gehen einmal an den Hauptcharakter:
-- den mit den meisten eigenen Sichtungen und Zähmungen (die tragen das Kürzel), bei Gleichstand das kleinere
-- Kürzel. Jeder Charakter prüft das beim Einloggen; wer nicht der Hauptcharakter ist, fängt bei null an, bis
-- sich der Hauptcharakter einloggt. Danach steht in ForeverHunterPetsDB.discoverOwner sein Kürzel („“: es gab
-- nichts zu übernehmen). Nicht ganz genau: Was ein anderer Charakter nach dem Update und vor diesem Einloggen
-- fand, steht auch im Konto und geht mit.
local function mergeList(a, b)   -- „1431,1429“ + „1429,1411“
  if not a then return b end
  for x in b:gmatch("%d+") do
    local have = false
    for y in a:gmatch("%d+") do if x == y then have = true; break end end
    if not have then a = a .. "," .. x end
  end
  return a
end

local function mergeCells(a, b)   -- „xyxy…“, jede Zelle einmal
  a = a or ""
  for i = 1, #b - 1, 2 do
    local cell, have = b:sub(i, i + 1), false
    for j = 1, #a - 1, 2 do if a:sub(j, j + 1) == cell then have = true; break end end
    if not have then a = a .. cell end
  end
  return a
end

local function takeOver()
  local db, char, me = ns.db, ns.char, ns.MyRep()
  if not (db and char and me) or db.discoverOwner ~= nil then return end
  if not (next(db.seenIn or {}) or next(db.loc or {})) then
    db.discoverOwner = ""
    return
  end
  local score = { [me] = 0 }
  for rep in pairs(db.myReps or {}) do score[rep] = 0 end
  for _, kind in ipairs({ { db.sights, ns.ParseSighting }, { db.obs, ns.ParseObservation } }) do
    for _, s in ipairs(kind[1] or {}) do
      local o = kind[2](s)
      if o and score[o.rep] then score[o.rep] = score[o.rep] + 1 end
    end
  end
  local best
  for rep, n in pairs(score) do
    if not best or n > score[best] or (n == score[best] and rep < best) then best = rep end
  end
  if best ~= me then return end
  char.seenIn = char.seenIn or {}
  for npc, list in pairs(db.seenIn or {}) do char.seenIn[npc] = mergeList(char.seenIn[npc], list) end
  char.loc = char.loc or {}
  for npc, maps in pairs(db.loc or {}) do
    char.loc[npc] = char.loc[npc] or {}
    for map, cells in pairs(maps) do char.loc[npc][map] = mergeCells(char.loc[npc][map], cells) end
  end
  db.discoverOwner = me
end

-- ---- Konto auffüllen (#318) ----
-- Fährten, Zellen und mit Wildtierkunde betrachtete Tiere stehen je Charakter und fürs Konto. Geht nur die Datei des
-- Kontos verloren, bekommt es sie beim Einloggen von jedem Charakter zurück. Das läuft immer: Eine Erkennung „Datei
-- fehlt“ verpasste Charaktere, die sich erst später einloggen. Gesperrtes ist beim Laden schon entfernt
-- (dropUnwanted, Core/Sightings.lua). Geteilt wird dadurch nichts sofort, der Charakter bekommt nichts dazu.
-- Eigene Zähmungen und Sichtungen stehen nur beim Konto und lassen sich so nicht zurückholen.
local function refillAccount()
  local db, char = ns.db, ns.char
  if not (db and char) then return end
  db.seenIn, db.loc, db.lore = db.seenIn or {}, db.loc or {}, db.lore or {}
  for npc, list in pairs(char.seenIn or {}) do db.seenIn[npc] = mergeList(db.seenIn[npc], list) end
  for npc, maps in pairs(char.loc or {}) do
    local own = db.loc[npc] or {}
    db.loc[npc] = own
    for map, cells in pairs(maps) do
      if own[map] ~= cells then own[map] = mergeCells(own[map], cells) end
    end
  end
  for npc in pairs(char.lore or {}) do db.lore[npc] = true end
end
ns.On("PLAYER_LOGIN", function()
  ns.SafeCall("discover", takeOver)   -- zuerst: Sie erkennt am leeren Konto, dass es nichts zu übernehmen gibt
  ns.SafeCall("discover", refillAccount)
end)

-- Die Probe „Kampf“ (E1) ist ausgewertet: Ein Kampf bringt nichts Zusätzliches, siehe
-- docs/technik/api-befunde.md. Ihre Reste in den SavedVariables werden gelöscht.
ns.On("ADDON_LOADED", function() if ns.db then ns.db.combatProbe = nil end end)

-- ---- Modus je Charakter (E2) ----
-- Komplettmodus (alles) oder Entdeckermodus (nur eigene Funde). Gewählt im Startdialog (UI/ModeDialog.lua)
-- oder in den Einstellungen; bis zur Wahl zeigt das Addon nichts, was spoilern könnte. modeChosen ist ein
-- eigenes Feld, weil die Einstellung beim Registrieren ihren Standard in discover schreiben könnte.
function ns.ModeChosen() return ns.char ~= nil and ns.char.modeChosen == true end
function ns.Discovering() return ns.ModeChosen() and ns.char.discover == true end

local modeListeners = {}
function ns.OnModeChanged(fn) modeListeners[#modeListeners + 1] = fn end
function ns.ModeChanged()
  for _, fn in ipairs(modeListeners) do ns.SafeCall("mode", fn) end
  if ns.ShowConfChanged then ns.ShowConfChanged() end   -- Ansichten neu aufbauen
end

function ns.SetMode(discover)
  if not ns.char then return end
  ns.char.discover = discover and true or false
  ns.char.modeChosen = true
  ns.ModeChanged()
end
