-- #305: Das Fenster „Neue Version“ wächst nie über den Bildschirm hinaus: Passt der Text nicht, scrollt er, Hinweis und
-- Knöpfe bleiben im Fenster. Der Mock kennt keine Höhen, deshalb hier nachgebildet: jeder Text ist TEXT hoch.
-- lädt: UI/Widgets.lua UI/ModeDialog.lua UI/WhatsNew.lua
local TEXT, SCREEN = 30.4, 768.3
local plain, news = CreateFrame, nil
function CreateFrame(kind, name, ...)
  local f = plain(kind, name, ...)
  local h, vs = 0, 0
  f.SetHeight = function(_, v) h = v end
  f.SetSize = function(_, _, v) h = v end
  f.GetHeight = function() return h + 0.0003 end   -- der Client rundet auf Pixel
  f.GetStringHeight = function() return TEXT end
  f.SetVerticalScroll = function(_, v) vs = v end
  f.GetVerticalScroll = function() return vs end
  if name == "ForeverHunterPetsNewsDialog" then news = f end
  return f
end
UIParent.GetHeight = function() return SCREEN end
Login()

NS.version = "1.9.0"
NS.ShowNews(NS.NEWS)
ok(news.items == 10 and news.more:IsShown(), "alle Versionen: 10 Punkte und Hinweis")
ok(news:GetHeight() <= SCREEN - 140, "Bildschirm 768: Fenster passt: " .. news:GetHeight())

SCREEN = 480
NS.ShowNews(NS.NEWS)
local sf = news.scroll
ok(news:GetHeight() <= SCREEN - 140, "kleiner Bildschirm: Fenster passt: " .. news:GetHeight())
ok(sf:MaxScroll() > 0 and sf.grip:IsShown(), "der Text scrollt, die Leiste ist da")
sf:ScrollTo(99999)
ok(sf:GetVerticalScroll() == sf:MaxScroll(), "bis ans Ende scrollen")

SCREEN = 768.3
NS.ShowNews({ NS.NEWS[1] })
ok(sf:MaxScroll() == 0 and not sf.grip:IsShown() and not news.more:IsShown(), "eine Version: keine Leiste, kein Hinweis")
ok(sf:GetVerticalScroll() == 0, "beim nächsten Zeigen wieder oben")
