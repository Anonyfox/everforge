# Battle.net helper: reuses lykos' roster.py client (token cached there); never prints secrets.
import sys, json, urllib.parse
sys.path.insert(0, '/Users/fox/projects/github.com/Anonyfox/lykos/recreation/wow/forever')
import roster
TOK = roster.token()
def get(path, ns=roster.NS_PROFILE, locale='en_GB'):
    roster.LOCALE = locale
    return roster.get(path, TOK, ns)
