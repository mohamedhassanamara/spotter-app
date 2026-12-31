#!/usr/bin/env python3
"""Puts our exercise set into the app: python3 tool/exercise_media/to_app.py   (after images.sh has drawn the pictures)

From the documents (library/*.yaml): names, other names, steps and what one needs (`kit`) go to assets/library/library.json; the moving picture and the
list picture of each exercise go to assets/library/steps/ and assets/library/small/.

Never changed here: the ids (history and routines point to them), and what training depends on, which lives in library.json itself:
muscles (`targets`), equipment, how the weight is logged (`load`), compound or isolation. A document with a new id is reported and
left out until library.json has an entry for it.
"""
import glob, json, os, re, shutil, sys

here = os.path.dirname(os.path.abspath(__file__))
root = os.path.dirname(os.path.dirname(here))
pictures = os.environ.get('OUT', os.path.join(root, 'build/exercise_media'))
assets = os.path.join(root, 'assets/library')


def plain(s):
    s = s.strip()
    return s[1:-1].replace("''", "'") if len(s) > 1 and s[0] == s[-1] and s[0] in '"\'' else s


def items(doc, key):
    m = re.search(rf'^{key}:[ \t]*(?:\[(.*)\])?[ \t]*\n((?:[ \t]*- .*\n?)*)', doc, re.M)
    if not m:
        return []
    if m[1]:
        return [plain(x) for x in m[1].split(',') if x.strip()]
    return [plain(x.strip()[2:]) for x in m[2].splitlines() if x.strip()]


def value(doc, key):
    m = re.search(rf'^{key}:[ \t]*([^#\n]*)', doc, re.M)
    return plain(m[1]) if m else ''


HELD = {'dumbbells': 'dumbbells', 'dumbbell': 'dumbbell', 'kettlebells': 'kettlebells', 'kettlebell': 'kettlebell', 'barbell': 'barbell', 'barbells': 'barbell',
        'ez bar': 'ez_bar', 'trap bar': 'trap_bar', 'smith machine': 'smith', 'landmine': 'landmine', 'plate': 'plate', 'plates': 'plate',
        'medicine ball': 'medicine_ball', 'cable': 'cable', 'bands': 'band', 'machine': 'machine', 'ab wheel': 'ab_wheel', 'towel': 'towel',
        'battle ropes': 'battle_ropes', 'sledgehammer': 'sledgehammer', 'tire': 'tire', 'straps': 'straps', 'rings': 'rings', 'triceps bar': 'triceps_bar',
        'wrist roller': 'wrist_roller', 'climbing rope': 'climbing_rope', 'pole': 'pole',
        'cambered bar': 'barbell', 'stability ball': 'exercise_ball'}
UNDER = {'bench': 'bench', 'ball': 'exercise_ball', 'half ball': 'half_ball', 'box': 'box', 'foam roller': 'foam_roller', 'medicine ball': 'medicine_ball',
         'dumbbell': 'dumbbell', 'balance board': 'balance_board'}
SHOWN = {'arm blaster': 'arm_blaster', 'two benches': 'bench', 'wall behind': 'wall',
         'wall in front': 'wall', 'ball behind': 'exercise_ball', 'weight on belt': 'dip_belt', 'weight on lap': 'plate', 'weight on back': 'plate',
         'weight on hips': 'plate', 'dumbbell between feet': 'dumbbell', 'band from knees': 'band', 'small ball between knees': 'small_ball',
         'small ball between ankles': 'small_ball', 'roller under thighs': 'foam_roller', 'roller under calves': 'foam_roller', 'roller under ankles': 'foam_roller',
         'rack with pins': 'power_rack', 'bench under head': 'bench', 'bench under arm': 'bench', 'top foot on bench': 'bench', 'sliding disc': 'sliding_disc',
         'band around waist': 'band', 'kettlebell on floor': 'kettlebell', 'two steps': 'step', 'wall at the side': 'wall', 'partner holds towel': 'towel',
         'arm slings': 'arm_slings', 'tire on floor': 'tire', 'roller behind knees': 'foam_roller', 'weight on chest': 'plate', 'pull-up cage': 'pull_up_bar',
         'staircase': 'step', 'strap behind calves': 'ankle_strap'}


def kit(doc):
    """What one needs for it, as in the picture: the names of the app's gear drawings (lib/features/library/domain/gear.dart)."""
    held, body, on = value(doc, 'equipment'), value(doc, 'body'), value(doc, 'on')
    shown = re.findall(r'[a-z -]+[a-z]', value(doc, 'also show').strip('[]'))
    out = [HELD[held]] if held in HELD else []
    if held == 'cable' and value(doc, 'handle') in ('rope', 'ankle'):
        out.append({'rope': 'rope_handle', 'ankle': 'ankle_strap'}[value(doc, 'handle')])
    if held != 'machine':
        if 'preacher pad' in shown:
            out.append('preacher_bench')
        elif body == 'hips on pad':
            out.append('back_extension')
        else:
            under = [on or ('bench' if body in ('seated', 'lying') else ''), value(doc, 'hands on'), value(doc, 'feet on')]
            out += [UNDER[u] for u in under if u in UNDER]
        if body == 'hanging' and 'arm slings' not in shown and held not in ('rings', 'climbing rope', 'pole', 'straps', 'towel'):
            out.append('pull_up_bar')
        if body == 'dips' and value(doc, 'hands on') == 'bench':  # drawn as one straight bar
            out = [k for k in out if k != 'bench'] + ['low_bar']
        elif body == 'dips' and held not in ('rings', 'straps'):
            out.append('dip_bars')
        if held in ('', 'none') and value(doc, 'hands on').isdigit() and 'wall in front' not in shown:
            out.append('low_bar' if value(doc, 'facing') == 'ceiling' else 'box')
        if value(doc, 'feet on').isdigit() and held != 'straps':
            out.append('step')
    if held == 'bands' and value(doc, 'name').startswith('Suspended'):
        out = ['straps']  # drawn with a band
    out += [SHOWN[s.strip()] for s in shown if s.strip() in SHOWN]
    if 'dumbbells' in out:
        out = [k for k in out if k != 'dumbbell']
    return list(dict.fromkeys(out))


docs = {}
for path in sorted(glob.glob(os.path.join(here, 'library/*.yaml'))):
    for doc in re.split(r'^---[ \t]*$', open(path, encoding='utf-8').read(), flags=re.M):
        found = re.search(r'^id:(.+)$', doc, re.M)
        if not found:
            continue
        id = plain(found[1])
        if id in docs:
            sys.exit(f'{id} has two documents')
        docs[id] = {'name': plain(re.search(r'^name:(.+)$', doc, re.M)[1]), 'aliases': items(doc, 'other names'), 'instructions': items(doc, 'steps'), 'kit': kit(doc)}

library = json.load(open(os.path.join(assets, 'library.json'), encoding='utf-8'))
before = json.dumps(library)
known = library['exercises'] + library['customs']
problems = [f'{i}: not in library.json yet' for i in docs if i not in {e['id'] for e in known}]
for e in known:
    d = docs.get(e['id'])
    if d is None:
        problems.append(f"{e['id']}: no document")
        continue
    if not d['instructions']:
        problems.append(f"{e['id']}: no steps")
    # A name it had stays findable.
    names = list(e.get('aliases', [])) + d['aliases'] + [e['name']]
    e['name'] = d['name']
    e['instructions'] = d['instructions']
    e['kit'] = d['kit']
    e['aliases'] = list(dict.fromkeys(n for n in names if n != d['name']))
    if not e['aliases']:
        del e['aliases']
    for kind in ('steps', 'small'):
        source, target = os.path.join(pictures, e['id'], f'{kind}.webp'), os.path.join(assets, kind, f"{e['id']}.webp")
        if not os.path.exists(source):
            problems.append(f"{e['id']}: no {kind}.webp, run images.sh")
            continue
        os.makedirs(os.path.dirname(target), exist_ok=True)
        shutil.copyfile(source, target)
for kind in ('steps', 'small'):
    for f in glob.glob(os.path.join(assets, kind, '*.webp')):
        if os.path.basename(f)[:-5] not in {e['id'] for e in known}:
            os.remove(f)
# The app installs the list again when this number changes.
if json.dumps(library) != before:
    library['version'] += 1
with open(os.path.join(assets, 'library.json'), 'w', encoding='utf-8') as f:
    head = {k: v for k, v in library.items() if k not in ('exercises', 'customs')}
    f.write(json.dumps(head, ensure_ascii=False, indent=1)[:-2])
    for key in ('exercises', 'customs'):
        rows = ',\n'.join('  ' + json.dumps(e, ensure_ascii=False) for e in library[key])
        f.write(f',\n "{key}": [\n{rows}\n ]')
    f.write('\n}\n')
print(f"{len(known)} exercises in the app, version {library['version']}")
print('\n'.join(problems[:40]))
sys.exit(1 if problems else 0)
