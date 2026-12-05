-- #234: Rückgruß und Austausch in beide Richtungen auch in der Gilde, derselbe Ablauf wie in der Gruppe (#156). Der Neue
-- grüßt einmal die Gilde; jedes Mitglied antwortet und flüstert den Rückgruß; darauf antwortet der Neue, ohne selbst
-- zurückzugrüßen. Höchstens zwei Grüße je Paar.

SENT = {}
C_ChatInfo.SendAddonMessage = function(_, msg, kind, target)
  SENT[#SENT + 1] = { msg = msg, kind = kind, target = target }
  if kind == "YELL" then return 4 end
  return 0
end
function IsInGuild() return true end
function IsInGroup() return false end
function IsInRaid() return false end
local function run() for _ = 1, 500 do RunTimers() end end
local function count(kind, target, pat)
  local n = 0
  for _, s in ipairs(SENT) do
    if s.kind == kind and (target == nil or s.target == target) and (pat == nil or s.msg:find(pat)) then n = n + 1 end
  end
  return n
end

-- Ein Mitglied, das schon online ist: Der Neue grüßt die Gilde
Login({ ui = { share = true }, obs = { "154;17;24423;2.0;1792400000;" } })
run()
SENT = {}
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.5.0;12", "GUILD", "Neuer Jaeger")
run()
ok(count("WHISPER", "Neuer Jaeger", "^H1;[^;]*;%d+;R$") == 1, "Mitglied flüstert dem Neuen den Rückgruß")
ok(count("WHISPER", "Neuer Jaeger", "^O1;") == 1, "Mitglied antwortet dem Neuen mit seinen Daten")

-- Derselbe Neue grüßt noch einmal (etwa nach /reload): keine zweite Antwort, kein zweiter Rückgruß
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.5.0;12", "GUILD", "Neuer Jaeger")
run()
ok(count("WHISPER", "Neuer Jaeger", "^H1;") == 1 and count("WHISPER", "Neuer Jaeger", "^O1;") == 1, "zweiter Gruß: nichts Neues")

-- Andere Seite: Der Neue bekommt den Rückgruß eines Mitglieds, antwortet und grüßt nicht zurück
SENT = {}
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.5.0;7;R", "WHISPER", "Altes Mitglied")
run()
ok(count("WHISPER", "Altes Mitglied", "^O1;") == 1, "auf den Rückgruß: Antwort mit den eigenen Daten")
ok(count("WHISPER", "Altes Mitglied", "^H1;") == 0, "auf den Rückgruß: kein Gruß zurück")

-- Ältere Version im Gildengruß wird ebenso beantwortet und bekommt den Rückgruß; ob sie ihn beantwortet, liegt bei ihr
SENT = {}
FireEvent("CHAT_MSG_ADDON", "FHPets", "H1;1.4.0;3", "GUILD", "Alter Jaeger")
run()
ok(count("WHISPER", "Alter Jaeger", "^H1;.*;R$") == 1 and count("WHISPER", "Alter Jaeger", "^O1;") == 1, "ältere Version: Antwort und Rückgruß")
