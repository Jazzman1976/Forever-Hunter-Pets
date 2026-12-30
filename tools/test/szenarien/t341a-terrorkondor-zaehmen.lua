-- #332: „Umwerfend“ im Rotkammgebirge, der erste Jagderfolg für das Zähmen eines bestimmten Tiers. Gefunden, mit
-- Wildtierkunde betrachtet oder von anderen Spielern gezähmt reicht nicht; die eigene Zähmung schon, mit „Funde anderer
-- Charaktere“ auch die eines anderen eigenen Charakters. Früher Gezähmtes wird beim Einloggen nachgetragen.
local D, de = NS.Data, NS.Locales.deDE
local NPC, MAP, ID = 428, 1433, "tame.1433.428"
C_Map = { GetMapInfo = function(id) return { name = "Zone " .. id } end }
local said = {}
NS.AnnounceFeats = function(fresh, late)
  for _, f in ipairs(fresh) do said[#said + 1] = (late and "late " or "live ") .. f.id end
end
local function told(s) for _, x in ipairs(said) do if x == s then return true end end return false end
local function feat() for _, f in ipairs(NS.Feats()) do if f.id == ID then return f end end end
local function obs(rep) return NPC .. ";18;17253;2.0;1;" .. rep end

ForeverHunterPetsCharDB = { discover = true, modeChosen = true, loc = {}, seenIn = {}, lore = {} }
Login({ loc = {}, seenIn = {}, lore = {}, obs = {} })
local me = NS.MyRep()
local other, foreign = "aaaa1111", "bbbb2222"
NS.db.myReps[other] = true
RunTimers()
local function set(...)
  NS.db.obs = { ... }
  NS.ObservationsChanged()
  NS.CheckFeatsNow()
end

-- ---- Eintrag ----
local f = feat()
ok(f and f.map == MAP and f.points == 1 and f.at == 1 and f.tame, "steht im Rotkammgebirge, ein Jagdpunkt")
ok(f.title == "Umwerfend" and de["Swept Off Your Feet"] == "Umwerfend", "Titel")
ok(NS.FeatGoal(f) == "Zähme: Terrorkondor" and de["Tame: %s"] == "Zähme: %s", "Satz: " .. NS.FeatGoal(f))
local before, after
for i, x in ipairs(NS.Feats()) do
  if x.id == "beast.1433.345" then before = i elseif x.id == ID then after = i end
end
ok(after == before + 1, "direkt nach „Dicker Brocken“")

-- ---- Was nicht reicht ----
for _, db in ipairs({ NS.char, NS.db }) do db.loc[NPC] = { [MAP] = "AA" } end
NS.CheckFeatsNow()
ok(NS.BeastStatus(NPC, MAP) == "found" and not NS.FeatDone(ID), "gefunden reicht nicht")
NS.StudyByLore(NPC, MAP, "AA")
RunTimers()
ok(NS.Studied(NPC) and NS.BeastStatus(NPC, MAP) == "known" and not NS.FeatDone(ID), "Wildtierkunde reicht nicht")
ok(not NS.TamedOwn(NPC), "studiert, aber nicht gezähmt")
set(obs(foreign), obs("cccc3333"), obs("dddd4444"))
ok(#NS.ObservationsOf(NPC) == 3 and not NS.FeatDone(ID), "Zähmungen anderer Spieler reichen nicht")
set("345;25;17253;2.0;1;" .. me)
ok(not NS.FeatDone(ID), "ein anderes Tier reicht nicht")

-- ---- Andere eigene Charaktere ----
set(obs(other))
ok(not NS.FeatDone(ID), "ohne „Funde anderer Charaktere“ zählt der andere Charakter nicht")
NS.char.shareFinds = true
NS.ModeChanged()
RunTimers()
ok(NS.FeatDone(ID) and NS.char.featsShared[ID] == "0;1" and not (NS.char.featsDone or {})[ID], "mit der Einstellung schon")
NS.char.shareFinds = false
NS.ModeChanged()
RunTimers()
ok(not NS.FeatDone(ID), "wieder aus: wieder offen")
NS.char.featsShared, said = nil, {}

-- ---- Die eigene Zähmung ----
set()
NS.db.obs = { obs(me) }
NS.ObservationsChanged()
NS.FeatsTouched()   -- wie nach dem Zähmen (Core/Observe.lua)
RunTimers()
ok(NS.char.featsDone[ID] == NOW .. ";1" and told("live " .. ID), "eben gezähmt: mit Datum und eigenem Banner")
set()
ok(NS.FeatDone(ID), "geschafft bleibt geschafft")

-- ---- Schon früher gezähmt: nachgetragen ----
NS.char.featsDone, NS.char.featsNew, said = nil, nil, {}
set(obs(me))
ok(NS.char.featsDone[ID] == "0;1" and NS.char.featsNew[ID] and told("late " .. ID), "früher gezähmt: nachgetragen, ohne Datum")
NS.char.featsDone, said = nil, {}
set(obs(""))
ok(NS.char.featsDone[ID] == "0;1", "auch eine alte Zähmung ohne Kürzel")

-- ---- Gesperrt ----
local blocked = NS.Blocked
NS.Blocked = function(npc, ...) return npc == NPC or blocked(npc, ...) end
ok(feat(), "gesperrt: geschafft bleibt")
NS.char.featsDone = nil
ok(not feat(), "gesperrt und offen: verschwindet")
NS.Blocked = blocked
