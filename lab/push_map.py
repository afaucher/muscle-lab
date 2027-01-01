"""Which pushes can it recover from? Pushes a body on the chest from eight sides, harder and harder, standing, walking and running, and draws who stays up.
    python lab/push_map.py run <human|four_arms> [tries from each side, 12] [only this: stand, walk or run] [chest, hips, head, shoulder or trip]     a few minutes; writes godot/tmp/push/<body>.txt, or <body>_<shoulder...>.txt
    python lab/push_map.py draw <human|four_arms> <mass, kg>                    writes godot/tmp/push/<body>.png and prints the table
The pushing itself is godot/bench/push_map.gd."""
import collections, math, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT = ROOT + '/godot/tmp/push'
EXE = '/godot/build/godot/Godot_v4.7-stable_win64_console.exe'
GODOT = os.environ.get('GODOT') or next((d + EXE for d in (ROOT, ROOT + '/../../..') if os.path.exists(d + EXE)), 'godot')      # a worktree uses the main folder's
HARD = {'stand': [10, 20, 30, 40, 50, 60, 80], 'walk': [0, 10, 20, 30, 40, 60], 'run': [0, 10, 20, 30, 40, 60]}
PART, TAG = 'chest', ''
SIDE = ['to its left', 'forwards and left', 'forwards', 'forwards and right', 'to its right', 'backwards and right', 'backwards', 'backwards and left']

def run(body, tries=12, only=None):
    def one(k):
        r = subprocess.run([GODOT, '--path', ROOT + '/godot', '--headless', 'res://bench/push_map.tscn', '--', 'push', k[0], str(k[1]), str(tries), PART, 'body=' + body], capture_output=True, text=True, timeout=560)
        got = [l for l in r.stdout.splitlines() if l.startswith('PUSH')]
        if len(got) != 8 * int(tries): print('only', len(got), 'tries for', k, r.stderr[-300:])
        return got
    os.makedirs(OUT, exist_ok=True); had = collections.defaultdict(list)      # finishes a run that was cut short; delete the file to start again
    if os.path.exists(f'{OUT}/{body}{TAG}.txt'):
        for l in open(f'{OUT}/{body}{TAG}.txt').read().splitlines(): had[l.split()[1], int(l.split()[2])].append(l)
    with ThreadPoolExecutor(13) as pool: rows = sum(pool.map(lambda k: had[k] if len(had[k]) == 8 * int(tries) else one(k), [(m, h) for m in HARD for h in HARD[m] if only in (None, m)]), [])
    rows += sum([had[k] for k in had if only not in (None, k[0])], [])
    open(f'{OUT}/{body}{TAG}.txt', 'w').write('\n'.join(rows)); print(len(rows), 'tries')

def read(body):
    up, of, early = collections.Counter(), collections.Counter(), collections.Counter()
    for l in open(f'{OUT}/{body}{TAG}.txt'):
        _, mode, hard, side, end, _ = l.split(); k = (mode, int(hard), int(side))
        if end in ('fell_before_the_push', 'never_ran'): early[mode] += 1; continue
        of[k] += 1; up[k] += end == 'ok'
    return up, of, early

def draw(body, mass):
    from PIL import Image, ImageDraw, ImageFont
    up, of, early = read(body); S = 2; shown = [m for m in HARD if any(k[0] == m for k in of)]; W, H = (80 + 580 * len(shown)) * S, 760 * S; ink, soft, paper = '#0b0b0b', '#52514e', '#fcfcfb'
    RAMP = [(205, 226, 251), (134, 182, 239), (57, 135, 229), (28, 92, 171), (13, 54, 107)]
    def shade(p): x = p * 4; i = min(3, int(x)); return tuple(round(a + (b - a) * (x - i)) for a, b in zip(RAMP[i], RAMP[i + 1]))
    font = lambda s, b=False: ImageFont.truetype('segoeuib.ttf' if b else 'segoeui.ttf', s * S)
    im = Image.new('RGB', (W, H), paper); d = ImageDraw.Draw(im); name = {'human': 'Human', 'four_arms': 'Four-armed man'}.get(body, body)
    d.text((40 * S, 22 * S), f'{name}: which pushes does he recover from?', ink, font(26, True))
    d.text((40 * S, 60 * S), 'Share still on his feet 5 s after a push on the chest, seen from above. Each ring outwards is a harder push.', soft, font(15))
    for m, mode in enumerate(shown):
        cx, cy = (330 + 580 * m) * S, 410 * S; hs = [h for h in HARD[mode] if h]; r0, dr = 44 * S, (232 - 44) * S / len(hs)
        d.text((cx, 100 * S), {'stand': 'Pushed while standing', 'walk': 'Pushed while walking', 'run': 'Pushed while running'}[mode], ink, font(18, True), anchor='mm')
        for i in reversed(range(len(hs))):
            R = r0 + dr * (i + 1)
            for s in range(8):
                p = up[mode, hs[i], s] / max(1, of[mode, hs[i], s]); mid = -45 * s          # forwards (2) is up on the picture, its left (0) on the left
                a = -(180 - 45 * s) ; a = 180 + 45 * s
                d.pieslice([cx - R, cy - R, cx + R, cy + R], a - 22.5, a + 22.5, fill=shade(p), outline=paper, width=2 * S)
        d.ellipse([cx - r0, cy - r0, cx + r0, cy + r0], fill=paper)
        for i, h in enumerate(hs):
            for s in range(8):
                p = up[mode, h, s] / max(1, of[mode, h, s]); a = math.radians(180 + 45 * s); r = r0 + dr * (i + .5)
                d.text((cx + r * math.cos(a), cy + r * math.sin(a)), str(round(100 * p)), '#ffffff' if p > .45 else ink, font(12), anchor='mm')
            a = math.radians(180 + 22.5); r = r0 + dr * (i + .5)
        for s, t in enumerate(['left', '', 'forwards', '', 'right', '', 'backwards', '']):
            if t: a = math.radians(180 + 45 * s); d.text((cx + 250 * S * math.cos(a), cy + 250 * S * math.sin(a)), t, ink, font(15, True), anchor={0: 'rm', 2: 'mm', 4: 'lm', 6: 'mm'}[s])
        if mode != 'stand': n = sum(of[mode, 0, s] for s in range(8)); d.text((cx, cy), f"no push\n{round(100 * sum(up[mode, 0, s] for s in range(8)) / max(1, n))}", ink, font(12), anchor='mm', align='center')
        d.text((cx, 692 * S), 'Rings, inside to outside: adds ' + ', '.join(f'{h / mass:.2f}'.lstrip('0') for h in hs) + ' m/s', soft, font(13), anchor='mm')
    x = W // 2 - 150 * S; d.text((x - 10 * S, 730 * S), '0% stay up', soft, font(13), anchor='rm')
    for i in range(200): d.rectangle([x + i * 1.5 * S, 722 * S, x + (i + 1) * 1.5 * S, 738 * S], fill=shade(i / 199))
    d.text((x + 310 * S, 730 * S), '100%', soft, font(13), anchor='lm')
    im.resize((W // S * 3 // 2, H // S * 3 // 2), Image.LANCZOS).save(f'{OUT}/{body}{TAG}.png')
    for mode in shown:
        print(mode, '(fell before the push, left out: %d)' % early[mode]); print(' ' * 20 + ''.join(f'{h:>7}' for h in HARD[mode]))
        for s in range(8): print(f'{SIDE[s]:<20}' + ''.join(f"{up[mode, h, s]:>4}/{of[mode, h, s]:<2}" for h in HARD[mode]))

if __name__ == '__main__':
    if sys.argv[1] == 'run' and len(sys.argv) > 5: PART = sys.argv[5]; TAG = '_' + PART
    if sys.argv[1] == 'run': run(sys.argv[2], *sys.argv[3:5])
    else: draw(sys.argv[2], float(sys.argv[3]))
