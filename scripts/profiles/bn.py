# Battle.net Profile API helper for Forever (EU). Credentials come from the environment
# (BLIZZARD_CLIENT_ID and BLIZZARD_CLIENT_SECRET, from https://develop.battle.net), or from an
# existing client module named roster (BNET_ROSTER_DIR) that provides token() and get().
# The token is cached in .cache/profiles/token.json (gitignored). Never prints secrets.
import base64, json, os, sys, time, urllib.error, urllib.parse, urllib.request
from pathlib import Path

API = 'https://eu.api.blizzard.com'
NS_PROFILE = 'profile-forever-eu'
CACHE = Path(__file__).resolve().parents[2] / '.cache/profiles/token.json'

def _token():
    if CACHE.exists():
        t = json.loads(CACHE.read_text())
        if t.get('expires_at', 0) > time.time() + 300:
            return t['access_token']
    cid, secret = os.environ['BLIZZARD_CLIENT_ID'], os.environ['BLIZZARD_CLIENT_SECRET']
    req = urllib.request.Request(
        'https://oauth.battle.net/token', data=b'grant_type=client_credentials',
        headers={'Authorization': 'Basic ' + base64.b64encode(f'{cid}:{secret}'.encode()).decode()})
    with urllib.request.urlopen(req, timeout=20) as r:
        t = json.load(r)
    t['expires_at'] = time.time() + t['expires_in']
    CACHE.parent.mkdir(parents=True, exist_ok=True)
    CACHE.write_text(json.dumps(t))
    CACHE.chmod(0o600)
    return t['access_token']

def _get(path, tok, ns, locale):
    q = urllib.parse.urlencode({'namespace': ns, 'locale': locale})
    req = urllib.request.Request(f'{API}{path}?{q}', headers={'Authorization': f'Bearer {tok}'})
    for attempt in range(3):
        try:
            with urllib.request.urlopen(req, timeout=20) as r:
                return json.load(r)
        except urllib.error.HTTPError as e:
            if e.code == 404:
                return None
            if e.code != 429 and e.code < 500:
                raise
        time.sleep(1 + attempt)
    return None

if 'BLIZZARD_CLIENT_ID' not in os.environ and os.environ.get('BNET_ROSTER_DIR'):
    sys.path.insert(0, os.environ['BNET_ROSTER_DIR'])
    import roster
    TOK = roster.token()
    def get(path, ns=NS_PROFILE, locale='en_GB'):
        roster.LOCALE = locale
        return roster.get(path, TOK, ns)
else:
    TOK = _token()
    def get(path, ns=NS_PROFILE, locale='en_GB'):
        return _get(path, TOK, ns, locale)
