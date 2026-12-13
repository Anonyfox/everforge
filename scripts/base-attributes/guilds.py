import sys, json
sys.path.insert(0, __import__('os').path.dirname(__file__))
import bn
from concurrent.futures import ThreadPoolExecutor
words = """legion phoenix asgard valhalla avalon forever eternal immortal nightfall dawn twilight shadow shadows
legacy dynasty empire order covenant alliance horde vanguard sentinels guardians wardens crusade crusaders
knights templars paladins brotherhood fellowship family friends brothers sisters clan tribe pack wolves wolfpack
dragons dragon phoenixes ravens raven crows eagles lions bears tigers vipers serpents scorpions hydra kraken
titans giants heroes champions legends myth mythos saga oath honor glory valor vigilance resolve
chaos mayhem havoc anarchy rebellion revolution insurgency renegades outlaws rogues bandits pirates
nemesis vengeance wrath fury rage storm thunder lightning tempest blizzard frost fire inferno ember embers
apex zenith pinnacle summit vertex prime alpha omega delta sigma infinity eclipse nova stellar cosmos
elysium nirvana paradise utopia eden sanctuary haven refuge citadel bastion fortress stronghold
hardcore casual casuals chill chillout relaxed vanilla classic oldschool nostalgia retro forevermore
deutschland germania heimat freunde familie stammtisch feierabend gemuetlich legende helden ritter orden
bruderschaft drachen woelfe raben adler loewen sturm donner feuer eis schatten licht nacht morgenrot
die-gilde gilde hausaufgaben kaffeekranz bierkeller taverne kneipe wirtshaus elternabend schulhof pause
method echo limit liquid complexity progress premonition exalted revered honored friendly neutral
onyxia ragnaros nefarian molten blackrock dalaran stormwind ironforge darnassus orgrimmar undercity thunderbluff
azeroth kalimdor elwynn westfall duskwood stranglethorn tanaris winterspring silithus
loot lootcouncil dkp wipe wipeclub onemore pull pullers afk brb lfg noobs pros tryhards
sunwell kings queens royals crown throne kingdom realm reign rise ascension awakened enlightened""".split()
def probe(w):
    r = bn.get(f'/data/wow/guild/{w}/roster')
    return (w, len(r['members'])) if r else None
with ThreadPoolExecutor(8) as ex:
    found=[x for x in ex.map(probe, words) if x]
print(len(words), 'probed;', found)
json.dump(found, open('.cache/profiles/guilds.json','w'))
