# Changelog

## 1.10.0 – 2026-12-29

Goals for your hunt: explorer mode gets *Hunting feats*, a tab with 120 goals, hunting points and a hunter rank that grows with them. On top of that, the *Zone* tab shows which ranks you still lack, and there is a lot of new data that you shared. A full release, straight without a beta.

**Please restart the game** after updating – this version brings new files, and `/reload` is not enough.

- **New tab: Hunting feats** (explorer mode only). 120 goals for your own finds: beasts found and studied, rare and elite beasts, ranks discovered, and goals for single zones.
  - **Made for the zone:** 62 of them belong to one zone and have a title of their own – find a group of beasts, or track down a rare one by its name. Where it lives is up to you to find out.
  - **Hunting points and hunter rank:** every hunting feat earns you hunting points, and they decide your hunter rank, from *Tracker* to the new *Master of the Wild*. The rank has moved from the title bar to this tab.
  - **The game's achievement banner** tells you when you achieve one. What you had already done before is credited in a single banner at your first login.
  - **Pick what you see:** open or achieved, and in the zones your current zone, all of them or a fixed one.
  - Not your thing? Switch off *Hunting feats* in the settings: no tab, no banner, no hunter rank.
- **Zone tab: ranks you still lack** carry a small red **x**, and the tooltips say *you lack it* or *you have it*.
- **Beast Lore and tameable beasts:** when you cast *Beast Lore*, the addon now notes whether the beast can be tamed and shares it. That helps to find beasts in the data that can't be tamed at all.
- **Trophies:** a beast that only other hunters have reported now hangs on the wall once 3 of them confirm it, just like in the *Zone* tab. Beasts you study yourself count at once.
- **Fixes:**
  - A rank no longer counts as *in reach* just because the level of a teaching beast is unknown.
  - The list in *Abilities* is sorted alphabetically in the German client, too.
  - If the addon's account file is lost, your characters keep their spawn points and trails and give them back to the account.
  - The tooltip of *Share observations* in the settings is German again in the German client.
- **More data from the game:** 13582 spawn points (1.9.0: 10583), 55 new pairs of beast and rank, and nine new ranks: Charge 5 and 6, Demoralizing Screech 3 and 4, Lightning Breath 6 and one more rank each for four abilities that are new in WoW Forever. Spiders learn Dash, crocolisks Claw, gorillas Bite and bats Dive. The specialization and diet of eight more families are known. 592 beasts (1.9.0: 593): five are new, and six are out, because there is too little proof that they can be tamed.

## 1.9.0 – 2026-12-22

A trophy wall for your hunt: the new *Trophies* tab collects every look a beast can have. On top of that, special beasts get a group of their own, every beast has one page with all there is to know, and there is a lot of new data that you shared. A full release, straight without a beta.

**Please restart the game** after updating – this version brings new files, and `/reload` is not enough.

- **New tab: Trophies.** Family by family, every look a beast can have hangs on the wall as a 3D model, with the beasts that wear it below. Pick a zone to see only what lives there.
  - In explorer mode a trophy has to be earned: it stays hidden until you have studied one of its beasts – by taming it or with *Beast Lore*. Counters per family and per zone show how far you are.
  - In complete mode the whole wall is open.
  - The wall grows as you play: beasts you find and beasts other hunters share show up even if the addon's data doesn't know them yet.
  - Only beasts that can be found: a beast needs at least one spawn point or one taming, from any player, before it hangs on the wall.
- **Special beasts in the *Zone* tab:** rare, elite and boss beasts and those with hardly any known spawn points now have their own group, so you know which ones may take a while to find. Beast icons are round, and their frame shows the classification – a silver dragon for rare, a golden one for elite and boss.
- **One page for every beast:** click a beast in *Abilities* or *Trophies* for its model, what it teaches, its spawn points, and the specialization and diet of its family. Eight families are known so far; cast *Beast Lore* on a beast to read the others yourself.
- **Tidier lists and start view:** hidden beasts take a single line that counts them, ability icons look the same in every tab, scroll bars can be dragged, and the start view explains both modes in fewer words.
- **Fixes:**
  - A beast you tamed no longer shows up in zones where you had only seen it from across the border.
  - Beast names with umlauts are sorted correctly in the German client.
  - Checkboxes always show their full frame.
  - A beast that somebody has tamed is no longer ruled out just because an NPC keeps one of the same kind, like the Vuldren Alpha.
- **More data from the game:** 593 beasts (1.8.0: 586), 10583 spawn points (1.8.0: 8225) and 98 new pairs of beast and rank. New ranks: Scorpid Poison 4, Lightning Breath 5, Thunderstomp 3 and rank 3 of an ability of birds of prey that is new in WoW Forever. Bats learn Bite and Cower. Three mounts that can't be tamed no longer show up.

## 1.8.0 – 2026-12-18

Beast Lore now reveals what a beast teaches – before you tame it. On top of that: a warning before you release a pet that knows more than you, a key to open the addon, several fixes and a lot of new data that you shared. A full release, straight without a beta.

**Please restart the game** after updating – this version brings new files, and `/reload` is not enough.

- **Beast Lore reveals what a beast teaches:** in explorer mode, cast *Beast Lore* on a wild beast, and the addon shows you which abilities and ranks it teaches – no need to tame it and give up your current pet. The beast then counts as *Beast studied*, just as if you had tamed it: its tick, tooltip, map and your progress follow. *Beast Lore* in WoW Forever doesn't list any abilities itself; the addon takes them from its data. If nobody knows yet what a beast teaches, the addon tells you so – then taming it is still the way to find out, and to share it with everyone. *Beast Lore* records and shares nothing new, and it doesn't count in dungeons and raids.
- **A warning before you release your pet:** if your active pet knows a rank you haven't learned yet, an orange **!** says so wherever you need it – in the *Abilities* list and on a beast's page, in the *Zone* tab, in the tooltip of the pet's spell on the pet bar and in the spellbook (*You lack it – don't release your pet*), and in front of the release entry in the pet's menu. The game's own confirmation stays as it is.
- **Open the window with a key:** set a key under *Options → Gameplay → Key Bindings → Forever Hunter Pets → Open the window*. No key is set by default.
- **Fixes:**
  - Every spawn point counts once. Spawn points that were in the data and also collected in game counted twice or more – under the map, on a beast's page and in how hard a beast is to reach.
  - In complete mode, the beast tooltip shows *No data* for a beast nobody knows anything about, instead of nothing.
  - The chat line after taming now names the attack speed, like the tooltip does: "Observed: … brought Faster Attack VI (1.2 s)".
  - The star next to the recommended teaching beast is gone. The beasts are sorted from easy to hard anyway.
- **More data from the game:** 586 beasts (1.7.0: 559), 8225 spawn points (1.7.0: 5532) and three new attack speeds: *Faster Attack VI* (1.2 s), *Faster Attack VII* (1.0 s) and *Slower Attack I* (2.4 s). New ranks Cower 5 and rank 4 of an ability that is new in WoW Forever, 14 gaps in training points and pet levels filled, and new teaching beasts for Charge, Bite, Web, Lightning Breath and more.

## 1.7.0 – 2026-12-12

Beasts you tame in dungeons and raids now count – and a lot of new data that you shared. A full release, straight without a beta.

- **Dungeons and raids as zones of their own:** a beast you tame inside an instance is now recorded and shared like any other. The instance shows up as a zone in both tabs, with the name the game gives it. There is no map and there are no spawn points inside, because the game does not reveal them – you see the world map with a short note instead. Beasts in instances only become known by taming them. Players on older versions don't receive these places until they update.
- **Names and families for beasts you tamed:** if the addon's data doesn't know a beast you tamed yet, the addon asks the game for its name and takes the family from your pet.
- **Hovering over *Track Beasts* dots on the minimap no longer picks up a trail:** the game now hides that text from addons, so this had stopped working. *Track Beasts* still shows you where beasts are; target them, hover over them or see their nameplate to pick up their trail. The hint in the *Zone* tab now says so.
- **More data from the game:** 559 beasts (1.6.0: 435), 5532 spawn points (1.6.0: 3291) and five new ranks of abilities that are new in WoW Forever. Wailing Caverns is the first dungeon in the data, with Kresh and two raptors. Turtles learn Cower. 23 gaps in training points and pet levels are filled, among them Great Stamina 9 and 10, Natural Armor 10, Claw 8, Bite 7, Dash 1 and Dive 1, and there are new teaching beasts. A beast in Orgrimmar that can't be tamed no longer shows up.

## 1.6.0 – 2026-12-06

Mostly new data that you shared – and more room to keep it. A full release, straight without a beta.

- **More room for shared Beast Training readings:** the addon now keeps up to 2000 readings from other players instead of 500. Since the channel arrived in 1.5.0, the old limit filled up quickly, and readings dropped out before they could make it into the addon's data. Readings of the highest ranks – more than 100 training points, such as Great Stamina 8 and 9 – were rejected until now; they come through as well. Your SavedVariables may grow by up to about 100 KB.
- **More data from the game:** 435 beasts (1.5.1: 344), 3291 spawn points (1.5.1: 2517), two new abilities – Thunderstomp for gorillas and a new one for bats – and Dive now also for birds of prey and wind serpents. New ranks such as Charge 4, Bite 7, Demoralizing Screech 2, Furious Howl 4, Lightning Breath 3 and 4, Dash 3 and Dive 2 and 3, plus higher ranks of several abilities that are new in WoW Forever. 45 more ranks now show their training points or pet level, among them Great Stamina 7 and 8 and Natural Armor 8 and 9, and there are many new teaching beasts, also for attack speed.

## 1.5.1 – 2026-12-05

A hotfix for the channel from 1.5.0.

- **Greetings in a full channel:** once the channel `ForeverHunterPetsNet` got busy, WoW Forever stopped telling the addon who is there, so nobody was greeted and nothing was shared through the channel. The addon now reads the channel's member list once after joining – without showing it in your chat – and greets up to 30 hunters from it as before. Guild and group sharing were not affected.
- Players on 1.5.0 still answer your greeting; they only start greeting others in a full channel once they update too.
- **More data from the game:** a lot of new data came in through the channel since 1.5.0. 344 beasts (1.5.0: 302), 2517 spawn points (1.5.0: 2354), two new abilities – Dive for carrion birds and Shell Shield for turtles – and new ranks such as Cower 6, Claw 5 to 8, Bite 6 and 8, Furious Howl 3, Scorpid Poison 2 and 3, Dash 2 and Prowl 2 and 3. Turtles learn Bite, tallstriders and hyenas learn Dash. 36 more ranks now show their training points or pet level, among them the resistances, Great Stamina and Natural Armor, and there are many new teaching beasts, also for attack speed.

## 1.5.0 – 2026-12-05

Sharing reaches hunters beyond your guild again – through a channel of its own. A full release, straight without a beta.

**Please restart the game** after updating – this version brings new files, and `/reload` is not enough.

- **A meeting point for hunters:** the addon joins the chat channel `ForeverHunterPetsNet` once per login. It never writes there: it greets up to 30 hunters in the channel with an invisible addon message, and the data is whispered the same way. Others in the channel can see your character name, like in any channel; the addon only stores a short code. The channel never takes the place of a default channel such as *General* or *Trade* and shows up in no chat window. Untick **Also share via the channel** in the settings to share with guild and group only.
- **`/fhp search` is gone:** the channel now finds other hunters for you. Greetings from older versions are still answered.
- **Sharing both ways in your guild:** whoever greets you in the guild now gets a greeting back, like in a group or by whisper, so both sides receive what the other one has.
- **Better answers:** answers no longer get lost when many players reply at once. They start with what is new – tames that differ from the addon's data first, then what isn't confirmed yet – and skip what you already sent that player within the last 30 days.
- **What's new after an update:** when you open the addon after an update, a small window shows what is new, once per account. `/fhp news` shows it again any time.
- **Fixes:** beasts that can't be tamed no longer show up as tamable – a companion of an NPC, a beast that fails with "Invalid target", and beasts you can't attack, such as the mounts next to the riding trainer.
- **More data from the game:** 302 beasts (1.4.0: 251), 2354 spawn points (1.4.0: 1997), a new ability – Dash for wolves and cats – and Charge rank 2 now shows its training points. There are new teaching beasts for Cower, Charge, Claw, Bite, Web and more, and many for attack speed.

## 1.4.0 – 2026-11-18

Training points and pet levels now travel between players, Beast Training is read more reliably, and the start view describes both modes anew. A full release, straight without a beta.

**Please restart the game** after updating – this version brings a new file, and `/reload` is not enough.

- **Training points and pet levels from other players:** ranks that other players found used to arrive without pet level and training points. Now the addon shares what *Beast Training* shows – only where the data still has a gap, and only what fits what is already known. As with everything else, a value counts once 3 characters have reported it, and it becomes part of the addon's data with the next update.
- **Beast Training is read more reliably:** the addon reads the window a little later (about 1.5 seconds after it opens) and only counts a list when two openings in a row show the same. If you hide rows with the window's filters, it briefly shows all rows and then puts your filters back – the list may jump, usually only the first two times per session.
- **Addon users first:** `/fhp search` now greets hunters you already have data from first, and they don't count towards the limit of 20 per search and 100 per session.
- **The start view, reworded:** explorer mode and complete mode are described anew – explorer mode as the hunt it is, complete mode as a plain reference book. The new `/fhp start` shows the start view again any time.
- **Help for players:** `/fhp` followed by any other word now lists only the commands meant for players. The chat output of `/fhp area` and `/fhp share` is translated.
- **Under the hood:** one combat and instance check everywhere, shared helpers instead of copies, and a sturdier import of the collected data.
- **More data from the game:** 251 beasts (1.3.0: 219), 1997 spawn points (1.3.0: 1558), a new ability – Prowl for cats – and the new ranks Cower 3, Bite 5 and Furious Howl 2. Charge rank 1 now shows its training points, and there are new teaching beasts for Cower, Claw, Bite, Furious Howl, Web and Faster Attack.

## 1.3.0 – 2026-11-14

Explorer mode explains itself. Many of you told us you didn't know what to do in explorer mode, that there were two modes at all, or how to switch – and that finding things didn't feel rewarding enough. This release is all about that.

**Please restart the game** after updating – this version brings a new file, and `/reload` is not enough.

- **Choose how you want to play:** the first start shows both modes side by side, each with an icon and a short description, so you can pick what suits you.
- **A short tour:** the first time you open the window in explorer mode, speech bubbles show you where the beasts, the checkboxes, the map and your progress are. It comes once per account; `/fhp tour` shows it again.
- **Switch with `/fhp mode`:** switch between explorer mode and complete mode any time. Before it reveals everything in complete mode, it asks first.
- **Four steps per beast:** *Never seen* (a hidden beast, only the count is known) → *Tracked* (name, family, level) → *Beast found* (now also whether it *teaches something* or *teaches nothing*) → *Beast studied* once you have tamed it (what it teaches, with ranks, and all known spawn points). The checkbox shows the step: empty, a dot, a tick.
- **What to do next:** hover over a beast in the *Zone* tab, or select one on the map, to read what to do next – look around, get closer, or tame it.
- **Your progress, in words:** the *Zone* tab counts in full sentences: "You have found 5 of 22 beasts", "You have studied 2 of 11 teaching beasts".
- **Where is the hunt worth it?** In explorer mode the zone list shows your progress per zone ("The Barrens 3/12", with a tick once you have found every beast there) and your total across all zones at the top.
- **Hunter rank:** a title for the beasts you have found across all zones – Tracker, Stalker, Warden, Master of the Wild – in the title bar of the window. Hover over it to see what the next rank needs.
- **Same data in both modes:** explorer mode now works on all the data, like complete mode. It only waits until you have found and studied a beast before it shows you what it knows. Where nobody knows anything yet, you now see a red **X** with *No data*.
- **Abilities tab in explorer mode:** zones and filters show the same ranks as in complete mode, with beasts you haven't studied yet as *N not studied yet*. The filter *you lack it, in reach* now works in explorer mode too.
- **Attack speed from the spellbook:** a pet's attack speed now comes only from the passive ability in its spellbook (*Faster Attack I* …). Buffs on your character can speed up your pet invisibly, and the addon took that for the beast's own speed. Old placeholder entries like *Attack speed 1.6 s* are gone.
- **Learning is noticed right away:** ranks you learn whose name in the game's message carries the rank (like *Claw (Rank 2)*) now get their tick at once – also from the pet trainer in town – not only after you open Beast Training.
- **More data from the game:** 219 beasts (1.2.0: 190), 1558 spawn points (1.2.0: 1209), and new teaching beasts for Cower, Charge, Claw, Bite, Scorpid Poison and Faster Attack.

## 1.2.0 – 2026-11-11

Sharing reaches beyond your guild again. Since WoW Forever went live, the hidden chat channel the addon used to reach other players has been blocked, so sharing only worked within your guild and group. This release opens new ways. Players with 1.1.0 already answer every greeting – the more of you update, the more data flows.

No game restart needed – `/reload` is enough.

- **New: `/fhp search`** looks for hunters who are online and sends each of them a greeting once per session – an invisible addon message. Those who have the addon share with you, and you with them. A `/who` of your own works the same way. The addon never searches by itself, and greets at most 20 hunters per search and 100 per session. The game's *Who* window opens when you search.
- **Greeting when you join a group or raid:** the addon now greets your group when you join, not only when you log in. Whoever greets you in a group or by whisper gets a greeting back, so both sides receive what the other one has.
- **Your sightings travel too:** when someone greets you, your answer now includes up to 10 beasts you sighted that the addon's data doesn't know yet – also those of your other characters, on other realms or the other faction.
- **Ready for the old ways to come back:** once per session the addon checks whether WoW Forever allows yelling to players nearby again, and uses it if so. `/fhp share test` briefly checks the old channel and leaves it again.
- **Sharing history:** your account file keeps a short history of sharing over your last 30 sessions – counts only, no names – so we can see whether the new ways work. `/fhp share` now also shows how many hunters answered your searches and which addon versions you heard from.
- **More data from the game:** 190 beasts (1.1.0: 178), 1209 spawn points (1.1.0: 1122), and new teaching beasts.

## 1.1.0 – 2026-11-08

The next full release, with everything from 1.1.0-beta.1 and one more fix. If you used the beta, only the last two points are new for you. New features will keep coming as beta versions first, until they are ready for the next full release.

**Please restart the game** after updating from 1.0.0 – this version brings new files, and `/reload` is not enough.

- **Your pet's level and experience at the pet frame:** a small level badge and an experience bar below the game's pet frame, with the exact numbers on hover. Both can be switched off in the settings (*Enable pet frame additions*).
- **One rule for everything other players report:** what 2 other players have reported is *uncertain*, from 3 players on it counts as confirmed – the same for which beast teaches a rank, a beast's name, family and level, where it lives, *teaches nothing* and attack speed. Uncertain data is only shown with *Show uncertain data*, with a **?** right after the value. What only one other player has reported is kept, but no longer shown.
- **New ranks found by others:** when other players tame a beast with a rank the addon doesn't know yet, your game looks up its name and rank. Once enough players saw it, the rank shows up in *Abilities* – with "pet level unknown" until someone finds out more.
- **The beast page shows the right beast:** the 3D model no longer shows a different beast you looked at before, while the game is still loading the new one.
- **Smaller fixes:** the beast page closes when you switch to explorer mode, and the German label of *Show finds of my other characters* is no longer cut off.
- **Privacy:** the self-test of `/fhp share` no longer stores the names of other players, and its log is cleared after a day.
- **New in this release – no false call for more proof:** the beast tooltip no longer says *Hunters need more proof of what this beast teaches* just because another player shared a taming of it, when the addon's data already confirms what it teaches.
- **More data from the game:** 178 beasts (1.0.0: 175), 1122 spawn points (1.0.0: 898), three new teaching beasts for Claw and Bite, and Faster Attack III is now confirmed for one more beast. Bite is now known for bears, Cower for boars and bears. A few entries reported by only one other player were dropped under the new rule.

## 1.1.0-beta.1 – 2026-11-07

The first beta on the way to 1.1.0. Betas now count up towards the next full release: 1.1.0-beta.1, 1.1.0-beta.2, … and then 1.1.0.

**Please restart the game** after updating – this version brings new files, and `/reload` is not enough.

- **Your pet's level and experience at the pet frame:** a small level badge and an experience bar below the game's pet frame, with the exact numbers on hover. Both can be switched off in the settings (*Enable pet frame additions*).
- **One rule for everything other players report:** what 2 other players have reported is *uncertain*, from 3 players on it counts as confirmed – the same for which beast teaches a rank, a beast's name, family and level, where it lives, *teaches nothing* and attack speed. Uncertain data is only shown with *Show uncertain data*, with a **?** right after the value. What only one other player has reported is kept, but no longer shown.
- **New ranks found by others:** when other players tame a beast with a rank the addon doesn't know yet, your game looks up its name and rank. Once enough players saw it, the rank shows up in *Abilities* – with "pet level unknown" until someone finds out more.
- **The beast page shows the right beast:** the 3D model no longer shows a different beast you looked at before, while the game is still loading the new one.
- **Smaller fixes:** the beast page closes when you switch to explorer mode, and the German label of *Show finds of my other characters* is no longer cut off.
- **Privacy:** the self-test of `/fhp share` no longer stores the names of other players, and its log is cleared after a day.
- **More data from the game:** 177 beasts (was 175), 1059 spawn points (was 898), three new teaching beasts for Claw and Bite; Bite is now known for bears and Cower for boars. A few entries reported by only one other player were dropped under the new rule.

## 1.0.0 – 2026-11-05

The first full release, now that WoW Forever is live. Thank you to everyone who hunted with the beta versions so far – what you found is in this version. New features will keep coming as beta versions first, until they are ready for the next full release.

- **Known beasts stay visible:** a beast the addon knows in a zone is no longer hidden there just because a single tooltip named an owner – for example the beasts hunters tame with the taming rod in their class quest. Beasts a player controls or has charmed are never taken as NPC companions, and taming a beast yourself proves it can be tamed on that map. What the addon's data says about a beast is never overruled by a single scan, only extended.
- **First-start window:** the note that the addon is in beta is gone, since this version is a full release.
- **More data from the game:** 175 beasts (was 172), 898 spawn points (was 798) – the first finds from the live servers.

No game restart needed – `/reload` is enough.

## 0.13.0-beta – 2026-10-29

Ready for the launch of WoW Forever on November 5. This version is about collecting: from day one, what hunters find reaches the addon in full.

- **New abilities and ranks found by others are kept:** a taming shared by another player used to be thrown away when it showed a spell the addon doesn't know yet – exactly the finds that are missing most. Now it is kept, and with enough players reporting it, it can become part of the addon's data. Until then it doesn't disprove anything you see. `/fhp share` tells you how many of the tamings from others contain unknown spells.
- **Tamings are matched more carefully:** a new pet only counts as the tamed beast if it shows up within 10 seconds after taming ends. A pet you summon later no longer gets mixed up with the beast you just tamed.
- **Stricter rules for what others report:** a report that reached you without knowing who sent it no longer helps to confirm anything, and an attack speed seen by others only counts once 3 players report it, like everything else.
- **Storage never stops collecting:** when the storage for other players' finds is full, the oldest entries make room for new ones, instead of nothing new being kept.
- **Clearer `/fhp share`:** rejected messages are listed once each, with how often they arrived.
- **More data from the game:** 172 beasts (was 169), 106 teaching beasts (was 107: two uncertain attack speed teachers dropped under the stricter rule, one new), 798 spawn points (was 695).

No game restart needed – `/reload` is enough.

## 0.12.0-beta – 2026-10-22

- **Companions of NPCs are no longer beasts:** a beast whose tooltip names an owner can't be tamed, so it no longer shows up in the *Zone* tab, in tracks or in the beast tooltip, and shared reports about it are ignored. Coming from 0.11.0: a wolf in the Barrens that belongs to an NPC hunter disappears from your lists.
- **New beasts found by others are good news:** when other hunters discovered new beasts in a zone since you last looked, the *Zone* tab tells you so once – instead of your progress quietly dropping from "8 of 8" to "8 of 9".
- **Clearer words for what you know:** tooltip, filters, headers and settings now say whom they mean – *you have it*, *you lack it*, *your pet has it* – instead of "learned" or "new".
- **Not only by colour:** the active tab has a bar below it, and the selected row has a stripe on its left.
- **Sharing explained in the game:** with sharing on, the first-start window and the setting tell you that confirmed observations become part of the addon's data under the MIT license. The first-start window now points to the *Zone* tab instead of a "book" that doesn't exist.
- **Less work in the background:** the *Abilities* list only rebuilds when you open it, not while the window is closed.
- **Calmer hidden channel:** with many players online, only a few answer each greeting, and your own finds are always sent before answers to others. `/fhp share` shows how many answers were sent or skipped.
- **Fixed:** the header of an ability in *Abilities* wraps instead of running past the right edge.
- **More data from the game:** 169 beasts (was 162), 107 teaching beasts (was 105), 695 spawn points (was 626).

No game restart needed – `/reload` is enough.

## 0.11.0-beta – 2026-10-20

- **Every character discovers on its own:** in explorer mode, what your other characters found no longer counts for this one. Prefer the old way? Switch on *Show finds of my other characters* below *Explorer mode* in the settings. Coming from 0.10.0: your main character (most sightings and tamings) keeps its finds, the others start from scratch.
- **Discoveries are celebrated:** in explorer mode, a taming that uncovers something in the *Zone* tab adds a chat line, for example *Discovered: Bite Rank 3 – Duskwood: 5 of 12 ranks*.
- **Explorer mode first:** the first-start window now recommends explorer mode, explains that the addon is in beta, and closing it without a choice starts you in explorer mode. Hover over the mode in the top right corner for a short explanation, click it to open the settings.
- **Uncertain ranks marked in the Zone tab:** in complete mode an uncertain rank carries a **?** there too, as in the beast tooltip, and the counters count what the list shows.
- **More trustworthy names:** a beast name reported by a single other player no longer overrides the known name; it needs 3 players like everything else. *Teaches nothing* from other players also needs 3 players now.
- **Fixed:** demons that cannot be tamed (such as the Felstalker) no longer show up as beasts.
- **Privacy:** shared data that reaches the project is stored in its public repository with the short code replaced by a new, secret one and the time cut to the day. Please don't post your account's SavedVariables file publicly.
- **More data from the game:** 162 beasts (was 134), 105 teaching beasts (was 85), 626 spawn points (was 385), 1 new ability taught by crocolisks.

No game restart needed – `/reload` is enough.

## 0.10.0-beta – 2026-10-18

- **Explorer mode wants to be explored:** the *Zone* tab shows every teaching beast and every ability rank of a zone as a tile – a red question mark until you found it, then its icon. Click a tile to see the beast on the map. Undiscovered beasts invite you to go stalking.
- **The Zone tab follows you:** it opens on your current zone (*Current zone*) and follows you as you travel. The tab is now called *Zone* (was *Area*).
- **New finds show up right away:** with *Current zone* selected in *Abilities*, abilities you just found appear without `/reload`.
- **Help wanted:** in complete mode the beast tooltip tells you when nobody knows yet what a beast teaches – tame it and help out.
- **More trustworthy sharing:** reports from other players only count once they reached you through at least two different players. Received tames are no longer dropped as "invalid", and `/fhp share` names the reason when something is rejected.
- **Fixed:** hunter spells no longer show up in the *Abilities* list; a new ability is recognized on the very first tame; opening *Beast Training* while a vendor, trainer or stable master window is open no longer mixes it up with the pet trainer; no more "No player named … is currently playing" messages when sharing.
- **More data from the game:** 134 beasts (was 69), 85 teaching beasts (was 46), 385 spawn points (was 221), 4 new abilities and 4 new pet families.

No game restart needed – `/reload` is enough.

## 0.9.0-beta – 2026-10-18

- **Shared observations count sooner:** what other players report counts as confirmed once 3 different players saw it (was 10).
- **Spawn points from other players** can now become part of the shipped data once 3 players found them.
- **Names in your language:** beast and family names show in your client's language wherever your game already knows them (tracks, your own pets), and names seen by players with your language need no confirmation.
- **No more false "0 TP":** ranks without a confirmed price show no cost instead of 0 (for example Swipe and Web).
- **Fixed:** the addon logo no longer appears on other pages of the game options, and scrolling the game options (for example *Social*) no longer reports that Forever Hunter Pets was blocked.
- **More data from the game:** 69 beasts (was 30), 52 teaching beasts (was 19), 221 spawn points (was 114).

**Please restart the game once after updating** – a new file was added, and `/reload` does not load it.

## 0.8.0 (beta) – 2026-10-17

First public beta.

- **Complete mode and explorer mode:** see everything that is known, or only what you discovered yourself and how much is still out there.
- **Abilities, Area and Training tabs**, beast tooltips, spawn points on the zone map, tracks and scent for beasts you have not found yet.
- **Collects as you play** – targeting, hovering, nameplates, *Track Beasts*, taming and *Beast Training* – and shares with other players of the addon in the game. `/fhp share` shows what was sent and received.
- Everything the addon knows was found in the game by its players. Shared observations may become part of the shipped data under the MIT license once enough players have confirmed them; only a short code is stored instead of character names.
