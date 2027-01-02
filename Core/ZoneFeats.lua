-- Forever Hunter Pets · Jagderfolge, die zu einem Gebiet passen (#325): je Gebiet höchstens eine Gruppe von Tieren, dazu
-- einzelne Tiere (rar, Elite oder Einzelgänger). Nur die Liste; gezählt und gemerkt wird in Core/Feats.lua. Konzept:
-- docs/konzept/konzept.md, §7.
-- Gezählt wird „gefunden“ in genau diesem Gebiet, bei einem Tier mit tame = true nur die eigene Zähmung (#332). Eine
-- weitere Zeile ist ein weiterer Jagderfolg.
-- Die Kennung entsteht aus Gebiet und kind bzw. npc („group.1440.bears“, „beast.1431.521“, mit tame „tame.1433.428“) und
-- ist gespeichert: Beides nie ändern, auch tame nicht; Titel, Zahl und Jagdpunkte schon.
-- Titel: witzig, aber nicht albern (Maintainer, 29.12.2026), je Sprache ein eigenes Wortspiel, keine Übersetzung. Hier
-- steht der englische, der deutsche in Locales/deDE.lua.
local _, ns = ...

local function set(...)
  local t = {}
  for _, npc in ipairs({ ... }) do t[npc] = true end
  return t
end

-- Was in einer Gruppe zählt: fam (eine Familie), notFam (jede andere, bekannte), elite (jede Elite) oder npcs (feste
-- Liste, wo die Familie nicht passt). Mit den ersten drei zählt auch ein Tier, das erst später entdeckt wird. Nie nach
-- gleichen Namensteilen: Die passen nicht in jeder Sprache zusammen. goal: der Satz, %d ist die Zahl.
ns.FEAT_KINDS = {
  wolves = { fam = 1, goal = "Find %d different wolves" },
  cats = { fam = 2, goal = "Find %d different cats" },
  spiders = { fam = 3, goal = "Find %d different spiders" },
  bears = { fam = 4, goal = "Find %d different bears" },
  boars = { fam = 5, goal = "Find %d different boars" },
  crocolisks = { fam = 6, goal = "Find %d different crocolisks" },
  carrionBirds = { fam = 7, goal = "Find %d different carrion birds" },
  crabs = { fam = 8, goal = "Find %d different crabs" },
  gorillas = { fam = 9, goal = "Find %d different gorillas" },
  raptors = { fam = 11, goal = "Find %d different raptors" },
  turtles = { fam = 21, goal = "Find %d different turtles" },
  bats = { fam = 24, goal = "Find %d different bats" },
  birdsOfPrey = { fam = 26, goal = "Find %d different birds of prey" },
  nonWolves = { notFam = 1, goal = "Find %d beasts that are not wolves" },
  elites = { elite = true, goal = "Find %d elite beasts" },
  snowLeopards = { npcs = set(1199, 1201, 260157, 269075), goal = "Find %d different snow leopards" },
  coyotes = { npcs = set(2727, 2728, 2729, 2730), goal = "Find %d different coyotes" },
  corrupted = { npcs = set(3225, 3226, 3227, 3228), goal = "Find %d corrupted beasts" },
}

-- uiMapID → Jagderfolge in der Reihenfolge der Ansicht. Ein einzelnes Tier hat keine Zahl.
ns.ZONE_FEATS = {
  [1411] = {   -- Durotar
    { kind = "corrupted", name = "Rotten to the Core", at = 4, points = 1 },
    { npc = 276198, name = "Velvet Paws", points = 3 },   -- Shal'ma
    { npc = 5823, name = "Death-Defying", points = 3 },   -- Todesschinder
  },
  [1412] = {   -- Mulgore
    { kind = "wolves", name = "Little Den on the Prairie", at = 3, points = 1 },
    { npc = 5807, name = "Scratching Post Wanted", points = 3 },   -- Der Kratzer
  },
  [1413] = {   -- Brachland
    { kind = "cats", name = "Savannah Prowler", at = 5, points = 1 },
    { npc = 5829, name = "The Last Laugh", points = 3 },   -- Snort der Spotter
  },
  [1416] = {   -- Alteracgebirge
    { npc = 14222, name = "Araga Saga", points = 3 },   -- Araga
  },
  [1417] = {   -- Arathihochland
    { kind = "carrionBirds", name = "Table Manners", at = 3, points = 1 },
  },
  [1418] = {   -- Ödland
    { kind = "coyotes", name = "Coyote Choir", at = 3, points = 1 },
  },
  [1420] = {   -- Tirisfal
    { kind = "bats", name = "Night Shift", at = 3, points = 1 },
    { npc = 274300, name = "Caught Cold", points = 3 },   -- Kaltkrächzer
  },
  [1421] = {   -- Silberwald
    { kind = "wolves", name = "Worg in Progress", at = 3, points = 1 },
  },
  [1424] = {   -- Vorgebirge des Hügellands
    { kind = "bears", name = "Gray Area", at = 3, points = 1 },
    { npc = 14279, name = "Creeping Up", points = 3 },   -- Kriechfänger
  },
  [1425] = {   -- Hinterland
    { kind = "nonWolves", name = "Strangers Among Wolves", at = 2, points = 1 },
    { npc = 2681, name = "Wolf on a Mission", points = 1 },   -- Raubwolf der Vilebranch
  },
  [1426] = {   -- Dun Morogh
    { kind = "snowLeopards", name = "Snowball Fight", at = 3, points = 1 },
    { npc = 1130, name = "Grin and Bjarn It", points = 3 },   -- Bjarn
    { npc = 1132, name = "Timber!", points = 3 },   -- Holzplanke
    { npc = 276111, name = "Giving Up the Ghost", points = 3 },   -- Geistfang
    { npc = 1961, name = "Manicure, Anyone?", points = 1 },   -- Marterklaue
  },
  [1429] = {   -- Wald von Elwynn
    { kind = "boars", name = "Five Hams", at = 5, points = 1 },
    { npc = 276189, name = "A Very Special Fur", points = 3 },   -- Borstenpelzmatriarchin
  },
  [1431] = {   -- Dämmerwald
    { kind = "spiders", name = "World Wide Web", at = 5, points = 1 },
    { npc = 521, name = "Wolf in Wolf's Clothing", points = 3 },   -- Lupos
    { npc = 574, name = "Along Came a Spider", points = 3 },   -- Naraxis
  },
  [1432] = {   -- Loch Modan
    { kind = "bears", name = "Bear Market", at = 3, points = 1 },
    { npc = 210107, name = "No Laughing Matter", points = 3 },   -- Kicher
    { npc = 14266, name = "Web Design", points = 3 },   -- Shanda die Weberin
    { npc = 14268, name = "Peer of the Air", points = 3 },   -- Lord Condar
    { npc = 1225, name = "Soot Stains", points = 1 },   -- Old Sooty
  },
  [1433] = {   -- Rotkammgebirge
    { npc = 345, name = "Big-Boned", points = 1 },   -- Stopfwanst
    { npc = 428, tame = true, name = "Swept Off Your Feet", points = 1 },   -- Terrorkondor: wirft einen beim Zähmen um
  },
  [1434] = {   -- Schlingendorntal
    { kind = "gorillas", name = "Monkey Business", at = 5, points = 1 },
  },
  [1435] = {   -- Sümpfe des Elends
    { kind = "crocolisks", name = "Sawmill", at = 3, points = 1 },
  },
  [1436] = {   -- Westfall
    { kind = "crabs", name = "Pinch Me", at = 3, points = 1 },
  },
  [1437] = {   -- Sumpfland
    { kind = "raptors", name = "A Tooth for a Tooth", at = 6, points = 3 },
    { npc = 271336, name = "Scheduled Carnage", points = 1 },   -- Massaker
    { npc = 1353, name = "The Whole Tooth", points = 1 },   -- Sarlatan
  },
  [1438] = {   -- Teldrassil
    { kind = "birdsOfPrey", name = "Owls to Darnassus", at = 3, points = 1 },
    { npc = 276101, name = "A Cry in the Night", points = 3 },   -- Nachtschrei
    { npc = 14430, name = "Shady Character", points = 3 },   -- Dämmerpirscher
  },
  [1439] = {   -- Dunkelküste
    { kind = "crabs", name = "Feeling Crabby", at = 6, points = 3 },
    { npc = 3619, name = "I Spy with My Little Eye", points = 1 },   -- Geistersäbler
  },
  [1440] = {   -- Ashenvale
    { kind = "bears", name = "Bears Come in Threes", at = 3, points = 1 },
  },
  [1441] = {   -- Tausend Nadeln
    { kind = "turtles", name = "Mirror, Mirror", at = 3, points = 1 },
    { npc = 4548, name = "Jaws of Steel", points = 1 },   -- Stahlbiss
  },
  [1442] = {   -- Steinkrallengebirge
    { kind = "spiders", name = "Gathering Moss", at = 5, points = 1 },
    { npc = 11921, name = "Besseleth in Person", points = 1 },   -- Besseleth
  },
  [1443] = {   -- Desolace
    { kind = "carrionBirds", name = "Nothing to Dread", at = 3, points = 3 },
  },
  [1444] = {   -- Feralas
    { kind = "wolves", name = "Dentist Appointment", at = 3, points = 1 },
  },
  [1445] = {   -- Düstermarschen
    { kind = "crocolisks", name = "Mudlarks", at = 4, points = 1 },
  },
  [1446] = {   -- Tanaris
    { kind = "carrionBirds", name = "Roc 'n' Roll", at = 2, points = 1 },
  },
  [1448] = {   -- Teufelswald
    { kind = "birdsOfPrey", name = "Zip Your Beak!", at = 3, points = 1 },
  },
  [1449] = {   -- Un'Goro
    { kind = "gorillas", name = "Going Bananas", at = 3, points = 1 },
    { npc = 9622, name = "Did Someone Call U'cha?", points = 1 },   -- U'cha
  },
  [1452] = {   -- Winterquell
    { kind = "bears", name = "Dentures", at = 4, points = 1 },
    { npc = 10806, name = "Ursius in Person", points = 1 },   -- Ursius
  },
  [1453] = {   -- Sturmwind
    { npc = 3581, name = "Down the Drain", points = 3 },   -- Kanalbestie
  },
  [2482] = {   -- Name noch nicht erfasst
    { npc = 249474, name = "Rust Bucket", points = 1 },   -- Rostlaubfuchs
  },
  [2521] = {   -- Insel Zephras
    { kind = "birdsOfPrey", name = "Earplugs Recommended", at = 3, points = 1 },
    { npc = 259388, name = "Lost in the Mist", points = 3 },   -- Nebelmähne
    { npc = 256492, name = "Light as a Feather", points = 3 },   -- Farnfeder
    { npc = 255887, name = "Outfoxed", points = 3 },   -- Slydris
  },
  [2548] = {   -- Name noch nicht erfasst
    { kind = "elites", name = "Triple Threat", at = 3, points = 3 },
    { npc = 258522, name = "Chimney Sweep", points = 1 },   -- Rußpelz
  },
}
