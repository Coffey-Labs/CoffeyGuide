# Hardcore audit: lists the plan quests that could get a Hardcore character killed, for a person to
# review and then tag in the plan data (hc = "skip", or hc = "warn" with hcWhy).
#
# usage:
#   lua5.1 tools/hardcore/dump_plans.lua . > plans.tsv
#   python3 -I tools/hardcore/audit.py plans.tsv <QuestieDB addon dir> <out dir>
#
# Reads QuestieDB's baked TOC (needs python cbor2). QuestieDB's data is GPLv3 or all rights
# reserved, so the report stays local: never commit it or copy it into the addon.
#
# Flags per quest:
#   escort  an escort ("escort/protect/defend/accompany" in the objective or event text)
#   event   another scripted objective (triggerEnd): waves, summons, rituals
#   elite   an objective mob is elite, rare elite or a boss
#   drop    an objective item drops only from elites
#   rare    an objective mob is a (non-elite) rare
#   over    the quest's objectives are done here but it's above the zone's level range
#   mobs    objective mobs are 3+ levels above the quest
# Mobs friendly to the plan's faction (quest critters, allies) are left out. Suggested skip: elite
# targets or drops; everything else is a warning.
# Dungeon and raid steps are left out: Hardcore groups do them on purpose.
import sys, os, re, csv, base64, collections

try:
    import cbor2
except ImportError:
    sys.exit("needs python cbor2 (pip install cbor2)")

tsv, qdir, out = sys.argv[1], sys.argv[2], sys.argv[3]
ROW = re.compile(r'^## X-(Quest|Item|Npc)-(\d+)-(\w+): (.*)$')
db = {'Quest': collections.defaultdict(dict), 'Item': collections.defaultdict(dict), 'Npc': collections.defaultdict(dict)}
version = '?'
toc = os.path.join(qdir, 'QuestieDB_Forever.toc')
for line in open(toc, encoding='utf-8', errors='replace'):
    if line.startswith('## Version:'): version = line.split(':', 1)[1].strip()
    m = ROW.match(line.rstrip('\n'))
    if not m: continue
    try: val = cbor2.loads(base64.b64decode(m.group(4).strip()))
    except Exception: continue
    rec, field = db[m.group(1)][int(m.group(2))], m.group(3)
    if field == 'S':
        items = val.items() if isinstance(val, dict) else enumerate(val, 1) if isinstance(val, list) else []
        for k, v in items:
            if isinstance(k, int) and v is not None: rec.setdefault(k, v)
    elif field.isdigit():
        rec[int(field)] = val

def s(v):
    if isinstance(v, (bytes, bytearray)): return v.decode('utf-8', 'replace')
    if isinstance(v, list): return ' '.join(s(x) for x in v if x is not None)
    return '' if v is None else str(v)

Q, I, N = db['Quest'], db['Item'], db['Npc']
RANK = {1: 'elite', 2: 'rare elite', 3: 'boss', 4: 'rare'}
ESCORT = re.compile(r'\b(escort|escorting|protect|defend|accompany|lead .{0,40} safely)\b', re.I)
OBJ_ACTS = {'kill', 'collect', 'use'}

def npc(i):
    r = N.get(i) or {}
    lo, hi = r.get(4), r.get(5)
    if isinstance(hi, int) and hi > 100: lo, hi = None, None   # scripted NPCs carry 9999
    return s(r.get(1)) or ('NPC %d' % i), lo, hi, r.get(6)

def friendly(i, faction):
    f = s((N.get(i) or {}).get(13))
    return bool(f) and (faction[:1] in f)

def lv(lo, hi):
    if lo is None: return '?'
    return str(lo) if hi in (None, lo) else '%s-%s' % (lo, hi)

# Quests in route order, with the plan rows that name them.
quests, order = {}, []
with open(tsv, encoding='utf-8') as f:
    for r in csv.DictReader(f, delimiter='\t'):
        if r['kind'] in ('dungeon', 'raid') or not r['quest']: continue
        key = (r['plan'], int(r['quest']))
        if key not in quests:
            quests[key] = {'rows': [], 'r': r}
            order.append(key)
        quests[key]['rows'].append((int(r['row']), r['act'], r['hc']))

findings = []
for key in order:
    plan, qid = key
    info, r = quests[key], quests[key]['r']
    q = Q.get(qid)
    if not q: continue
    ql = q.get(5)
    flags, notes = [], []
    obj = q.get(10) if isinstance(q.get(10), list) else []
    mobs = []
    if len(obj) >= 1 and isinstance(obj[0], list):
        mobs += [o[0] for o in obj[0] if isinstance(o, list) and o and isinstance(o[0], int)]
    if len(obj) >= 5 and isinstance(obj[4], list):
        for kc in obj[4]:
            if isinstance(kc, list) and kc and isinstance(kc[0], list):
                mobs += [x for x in kc[0] if isinstance(x, int)]
    for m in dict.fromkeys(mobs):
        if friendly(m, r['faction']): continue
        name, lo, hi, rank = npc(m)
        if rank in (1, 2, 3):
            flags.append('elite'); notes.append('%s (%s, %s)' % (name, RANK[rank], lv(lo, hi)))
        elif rank == 4:
            flags.append('rare'); notes.append('%s (rare, %s)' % (name, lv(lo, hi)))
        if ql and hi and hi >= ql + 3:
            flags.append('mobs'); notes.append('%s is level %s' % (name, lv(lo, hi)))
    if len(obj) >= 3 and isinstance(obj[2], list):
        for o in obj[2]:
            if not (isinstance(o, list) and o and isinstance(o[0], int)): continue
            drops = [d for d in ((I.get(o[0]) or {}).get(2) or []) if isinstance(d, int)]
            drops = [d for d in drops if not friendly(d, r['faction'])]
            if drops and all(npc(d)[3] in (1, 2, 3) for d in drops):
                flags.append('drop')
                d0 = npc(drops[0])
                notes.append('%s drops from %s (%s, %s)%s' % (s((I.get(o[0]) or {}).get(1)) or o[0], d0[0],
                             RANK[d0[3]], lv(d0[1], d0[2]), ' +%d more' % (len(drops) - 1) if len(drops) > 1 else ''))
    text = s(q.get(8))
    trig = s(q.get(9)[0]) if isinstance(q.get(9), list) and q.get(9) else ''
    if ESCORT.search(trig) or ESCORT.search(text):
        flags.append('escort'); notes.append(trig or text[:90])
    elif trig:
        flags.append('event'); notes.append(trig)
    here = any(a in OBJ_ACTS for _, a, _ in info['rows'])
    try: smax = int(r['max'])
    except ValueError: smax = None
    if ql and smax and ql > smax + 1 and here:
        flags.append('over'); notes.append('quest %d, zone %s-%s' % (ql, r['min'], r['max']))
    if not flags: continue
    flags = list(dict.fromkeys(flags))
    if flags == ['event'] and not here: continue
    suggest = 'skip' if ('elite' in flags or 'drop' in flags) else 'warn'
    tagged = ','.join(sorted({h for _, _, h in info['rows'] if h}))
    findings.append({'plan': plan, 'title': r['title'], 'faction': r['faction'], 'zone': '%s-%s' % (r['min'], r['max']),
                     'quest': qid, 'name': r['name'], 'qlevel': ql or '', 'flags': ' '.join(flags),
                     'suggest': suggest, 'tagged': tagged,
                     'rows': ' '.join('%d:%s' % (i, a) for i, a, _ in info['rows']), 'why': '; '.join(dict.fromkeys(notes))})

os.makedirs(out, exist_ok=True)
cols = ['faction', 'plan', 'title', 'zone', 'quest', 'name', 'qlevel', 'flags', 'suggest', 'tagged', 'rows', 'why']
with open(os.path.join(out, 'hardcore-audit.csv'), 'w', newline='', encoding='utf-8') as f:
    w = csv.DictWriter(f, fieldnames=cols); w.writeheader(); w.writerows(findings)

count = collections.Counter(f['suggest'] for f in findings)
byflag = collections.Counter(x for f in findings for x in f['flags'].split())
md = ['# Hardcore audit', '',
      'QuestieDB %s. %d quests flagged on the route (%d suggested skip, %d warn); dungeon and raid steps left out.'
      % (version, len(findings), count['skip'], count['warn']), '',
      'Flags: ' + ', '.join('%s %d' % kv for kv in byflag.most_common()), '',
      'A suggestion is only a starting point: check each in game or on Wowhead before tagging it.', '']
last = None
for f in findings:
    if f['plan'] != last:
        md += ['', '## %s (%s, %s)' % (f['title'], f['faction'], f['zone']), '',
               '| Quest | Lvl | Flags | Suggest | Rows | Why |', '|---|---|---|---|---|---|']
        last = f['plan']
    md.append('| %s (%s)%s | %s | %s | **%s** | %s | %s |' % (f['name'], f['quest'],
              ' [tagged %s]' % f['tagged'] if f['tagged'] else '', f['qlevel'], f['flags'], f['suggest'],
              f['rows'], f['why'].replace('|', '/')))
open(os.path.join(out, 'hardcore-audit.md'), 'w', encoding='utf-8').write('\n'.join(md) + '\n')
print('flagged %d quests: %s; %s' % (len(findings), dict(count), dict(byflag)))
