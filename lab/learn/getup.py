"""Teaches a body to get up from any fall, on the graphics card.

    getup.py run   <body folder> <out folder> <hours>     trains; steps aside while a game is open, and goes on where it was
    getup.py work  <body folder> <out folder> <hours>     one stretch of training (what "run" starts)
    getup.py give  <body folder> <out folder> <file>      writes the controller for the game (native/src/learned.cpp reads it)
    getup.py try   <body folder> <out folder> <falls>     the result in the ordinary physics, on the processor, with no help

It is held up by a lift that gets weaker each time it succeeds and is gone in the end. Nobody shows it how.
"""
import os
os.environ.setdefault("OPENBLAS_NUM_THREADS", "8"); os.environ.setdefault("OMP_NUM_THREADS", "8")
import sys, time, json, ctypes, subprocess
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
N, T, LONG, LIFT = 2048, 24, 500, .8          # copies; steps between lessons; steps in one try (10 s); lift at first, as a share of its weight
GAMMA, LAM = .995, .95
STEP = float(os.environ.get("STEP", .002))          # the physics step, the game's own. Learned at .004 it stood in 44 of 48 falls there and in 8 of 48 at .002: start at .004 if you like, it is twice as fast, but finish at .002
TOP = float(os.environ.get("TOP", 0))          # trembling to begin again with, when going on from a net that has lost it
FADE = float(os.environ.get("FADE", .994))          # how fast the trembling goes, a lesson
SHAKE = float(os.environ.get("SHAKE", 0))          # "try" with the trembling of the training, to tell a wrong physics from a controller that needs it


# ---------------------------------------------------------------- is anybody playing?
class Entry(ctypes.Structure):
    _fields_ = [("size", ctypes.c_ulong), ("use", ctypes.c_ulong), ("pid", ctypes.c_ulong), ("heap", ctypes.c_size_t), ("mod", ctypes.c_ulong), ("threads", ctypes.c_ulong), ("parent", ctypes.c_ulong), ("pri", ctypes.c_long), ("flags", ctypes.c_ulong), ("exe", ctypes.c_wchar * 260)]


QUIET = {}          # process number: does it run without a picture?


def quiet(pid):
    """a Godot started with --headless draws nothing, so it does not need the card. If in doubt, it does."""
    if pid not in QUIET:
        try: line = subprocess.run(["powershell", "-NoProfile", "-Command", f"(Get-CimInstance Win32_Process -Filter 'ProcessId={int(pid)}').CommandLine"], capture_output=True, text=True, timeout=20).stdout
        except Exception: return False
        QUIET[pid] = "--headless" in line or not line.strip()          # no line: it has ended meanwhile
    return QUIET[pid]


def playing():
    k = ctypes.windll.kernel32; k.CreateToolhelp32Snapshot.restype = ctypes.c_void_p; h = ctypes.c_void_p(k.CreateToolhelp32Snapshot(2, 0)); e = Entry(); e.size = ctypes.sizeof(Entry); ok = k.Process32FirstW(h, ctypes.byref(e)); found = None
    while ok:
        n = e.exe.lower().replace("-", "").replace("_", "").replace(" ", "")
        if (n.startswith("godot") or n.startswith("musclelab")) and not quiet(e.pid): found = e.exe; break
        ok = k.Process32NextW(h, ctypes.byref(e))
    k.CloseHandle(h); return found


# ---------------------------------------------------------------- the network, by hand: three layers, smooth bends
class Net:
    def __init__(s, sizes, rng, last=.01):
        s.W = []
        for i, (a, b) in enumerate(zip(sizes, sizes[1:])):
            Q = np.linalg.qr(rng.normal(size=(max(a, b), max(a, b))))[0][:a, :b] * (last if i == len(sizes) - 2 else 1.3); s.W += [Q.astype(np.float32), np.zeros(b, np.float32)]
        s.m = [np.zeros_like(w) for w in s.W]; s.v = [np.zeros_like(w) for w in s.W]; s.n = 0

    def __call__(s, x, keep=False):
        h = [x]; L = len(s.W) // 2
        for i in range(L):
            x = x @ s.W[2 * i] + s.W[2 * i + 1]
            if i < L - 1: x = np.tanh(x)
            h.append(x)
        s.h = h if keep else None; return x

    def back(s, g):
        out = [None] * len(s.W); L = len(s.W) // 2
        for i in reversed(range(L)):
            if i < L - 1: g = g * (1 - s.h[i + 1] ** 2)
            out[2 * i] = s.h[i].T @ g; out[2 * i + 1] = g.sum(0); g = g @ s.W[2 * i].T if i else None
        return out

    def step(s, g, lr, most=1.):
        size = np.sqrt(sum(float((x * x).sum()) for x in g)); k = min(1., most / (size + 1e-6)); s.n += 1
        for w, x, m, v in zip(s.W, g, s.m, s.v):
            x = x * k; m += .1 * (x - m); v += .001 * (x * x - v); w -= lr * (m / (1 - .9 ** s.n)) / (np.sqrt(v / (1 - .999 ** s.n)) + 1e-5)


class Scale:
    """keeps every number the network sees around one in size"""
    def __init__(s, n): s.mean = np.zeros(n); s.var = np.ones(n); s.n = 1e-2
    def learn(s, x):
        m, v, k = x.mean(0), x.var(0), len(x); d = m - s.mean; t = s.n + k; s.var = (s.var * s.n + v * k + d * d * s.n * k / t) / t; s.mean = s.mean + d * k / t; s.n = min(t, 2e7)
    def __call__(s, x): return np.clip((x - s.mean) / np.sqrt(s.var + 1e-6), -6, 6).astype(np.float32)


# ---------------------------------------------------------------- what is good
def reward(b, s, a, last, act):
    """high head, trunk upright, feet flat and under its weight; once it stands: stand quietly, as it does at rest. Little effort, no jerks."""
    head, com, foot = np.clip(s["high"][:, 0] / b.tall, 0, 1), s["high"][:, 1] / b.com, np.maximum(0, s["high"][:, 2] - b.ankle)
    up = (s["up"][:, 2] + 1) / 2; under = np.exp(-(s["dist"] / .22) ** 2); flat = np.exp(-(foot / .08) ** 2); stood = np.clip((head - .8) / .15, 0, 1) * np.clip((s["up"][:, 2] - .7) / .25, 0, 1)
    still = np.exp(-(s["go"] ** 2).sum(1) / .3 - (s["turn"] ** 2).sum(1) / 2); like = np.exp(-(s["q"] ** 2).mean(1) / .08)
    gap = s["parts"][:, 3:6] - s["parts"][:, :3]; off = np.linalg.norm(gap[:, :2] - b.gap[:2], axis=1); wide, front = np.abs(gap[:, 0] - b.gap[0]), np.abs(gap[:, 1] - b.gap[1]); side = .3 * np.clip(1 - off / .8, 0, 1) + .35 * np.exp(-wide / .07) + .35 * np.exp(-front / .12)          # left foot from right foot, seen from the trunk: side by side as it stands at rest, never crossed (its legs do not touch each other in the physics). Every centimetre counts, from far off too: else it stays in the split it got up with. Width counts by itself: else it stood as on a tightrope, one foot before the other, and the game's standing controller could not hold that
    # upright counts most (the two at the end of stood): the game's standing controller held it in 62 of 71 tries when it took over within 6 degrees of upright, and in 10 of 34 beyond 12. A 40 cm split it can hold
    near = np.exp(-s["dist"] / .4)          # counts from far off: without it he learned to sit with his legs out, and stayed there
    r = .8 * head + .8 * np.clip(com, 0, 1) + .4 * up + near * (.4 + .8 * up) + .3 * under * flat + .2 * flat + stood * near * (1.5 + .8 * still + 1.6 * like + .5 * under + 5 * side + 2 * np.exp(-(1 - s["up"][:, 2]) / .015) + 2 * np.exp(-(1 - s["up"][:, 2]) / .004)) - .6 * np.clip(-gap[:, 0], 0, .3) / .3 - 1.5 * act - .04 * ((a - last) ** 2).mean(1) - .003 * (s["v"] ** 2).mean(1) - .02 * (a ** 2).mean(1)
    return (r * .03).astype(np.float32), (head > .85) & (s["dist"] < .3)


FEET, LEAN = [], []


def high_(b, s): return (s["high"][:, 0] > .85 * b.tall) & (s["dist"] < .3)


def fallen(b, Crowd, wp, n, rng):
    """poses it can be lying in: stood up tilted, pushed, with its limbs any way, and left to drop"""
    c = Crowd(b, n); PQ = np.tile(b.stand, (n, 1)); PQ[:, 4] += rng.normal(0, .5, n); PQ[:, 5] += rng.normal(0, .8, n); PQ[:, 3] = rng.uniform(-3.1, 3.1, n); PQ[:, 2] += .15
    PV = np.zeros((n, b.m.nv)); PV[:, :2] = rng.normal(0, 1.2, (n, 2)); PV[:, 3:6] = rng.normal(0, 1.5, (n, 3)); c.reset(np.arange(n), wp.array(PQ, dtype=wp.float32), wp.array(PV, dtype=wp.float32))
    for i in range(250):
        if i in (0, 60, 130): c.a.assign((rng.normal(0, .45, (n, b.nact)) * (1 if i < 130 else .6)).astype(np.float32))
        c.tick()
    q = c.wd.qpos.numpy(); s = c.see(); ok = np.isfinite(q).all(1) & (np.abs(q[:, :3]).max(1) < 8) & (s["com"][:, 2] < .45) & (np.abs(c.wd.qvel.numpy()).max(1) < 12); q[:, :2] = 0; return q[ok]


def splits(b, n, rng):
    """standing with one foot before the other, from hardly to far, and from wide to crossed: from here it learns to bring its feet side by side"""
    import mujoco; j = lambda x: b.m.joint(x).qposadr[0]; Q = np.tile(b.stand, (n, 1)); Q[:, b.led] += rng.normal(0, .06, (n, len(b.led))); a = rng.uniform(-.45, .45, n)
    for z, k in (("_l", 1), ("_r", -1)): Q[:, j("hip_flexion" + z)] += k * a; Q[:, j("hip_adduction" + z)] += rng.uniform(-.05, .12, n)
    Q = b.whole(Q); d = mujoco.MjData(b.m)
    for q in Q:
        d.qpos[:] = q; mujoco.mj_kinematics(b.m, d); q[2] += b.toe + .01 - min(d.xpos[f][2] - (b.ankle - b.toe if i < 2 else 0) for i, f in enumerate(b.feet))
    return Q


def save(f, **k):
    np.savez(f + ".new.npz", **k)
    for i in range(20):          # a virus scanner or a reader may have it open for a moment
        try: return os.replace(f + ".new.npz", f)
        except PermissionError: time.sleep(.2)
    print("could not replace", f, flush=True)


def load(f):
    with np.load(f) as z: return {k: z[k] for k in z.files}


def pack(net, tag): return {f"{tag}{i}": w for i, w in enumerate(net.W)} | {f"{tag}m{i}": w for i, w in enumerate(net.m)} | {f"{tag}v{i}": w for i, w in enumerate(net.v)} | {tag + "n": net.n}


def unpack(net, z, tag): net.W = [z[f"{tag}{i}"] for i in range(len(net.W))]; net.m = [z[f"{tag}m{i}"] for i in range(len(net.W))]; net.v = [z[f"{tag}v{i}"] for i in range(len(net.W))]; net.n = int(z[tag + "n"])


# ---------------------------------------------------------------- training
def work(folder, out, hours):
    global FEET, LEAN
    from card import Body, Crowd, wp, mjw
    os.makedirs(out, exist_ok=True); rng = np.random.default_rng(int(time.time())); b = Body(folder, step=STEP); log = lambda *a: (print(*a, flush=True), open(f"{out}/log.txt", "a").write(" ".join(map(str, a)) + "\n")); K = b.nact; O = b.nobs + K
    F = f"{out}/fallen.npy"
    if not os.path.exists(F): q = np.concatenate([fallen(b, Crowd, wp, 2048, rng) for _ in range(2)]); np.save(F, q); log("fallen poses:", len(q))
    lie = np.load(F); L0 = len(lie); up_ = np.tile(b.stand, (512, 1)); up_[:, b.led] += rng.normal(0, .08, (512, len(b.led))); up_ = b.whole(up_); up_[:, 2] += .01
    up_ = np.concatenate([up_, splits(b, 1024, rng)]); PQ = np.concatenate([lie, up_]); PV = np.zeros_like(PQ); PV[L0:, :2] = rng.normal(0, .2, (len(up_), 2)); P_, V_ = wp.array(PQ, dtype=wp.float32), wp.array(PV, dtype=wp.float32)
    pi, vf = Net((O, 256, 128, K), rng), Net((O + 1, 256, 128, 1), rng, 1.); ls = np.full(K, np.log(.5), np.float32); lm, lv = np.zeros(K, np.float32), np.zeros(K, np.float32); sc = Scale(O); lift = np.full(N, LIFT); top = 1.; it = 0; lr = 3e-4; seen_ = 0; f = f"{out}/net.npz"
    if os.path.exists(f):
        z = load(f); unpack(pi, z, "p"); unpack(vf, z, "c"); ls, lm, lv = z["ls"].copy(), z["lm"].copy(), z["lv"].copy(); sc.mean, sc.var, sc.n = z["mean"], z["var"], float(z["n"]); lift = z["lift"].copy(); top = float(z["top"]) if "top" in z else float(np.exp(ls).max()); ls = np.maximum(ls, np.log(TOP)).astype(np.float32) if TOP and not os.path.exists(f"{out}/log.txt") else ls; top = max(top, float(np.exp(ls).max())); it = int(z["it"]); lr = float(z["lr"]); seen_ = float(z["seen"]); log("going on from lesson", it)
    keep = lambda: save(f, **pack(pi, "p"), **pack(vf, "c"), ls=ls, lm=lm, lv=lv, mean=sc.mean, var=sc.var, n=sc.n, lift=lift, top=top, it=it, lr=lr, seen=seen_)
    c = Crowd(b, N); age = rng.integers(0, LONG, N); alone = np.arange(N) < N // 8; lift[alone] = 0; quiet_ = np.arange(N) < N // 16; learns = np.tile(~quiet_, T)          # an eighth always starts lying down with no help. Half of those do not tremble either: they are the measure, and nothing is learned from them
    start = lambda w: np.where(alone[w] | (rng.random(len(w)) < .65), rng.integers(0, L0, len(w)), rng.integers(L0, len(PQ), len(w)))
    with wp.ScopedCapture() as g_: mjw.kinematics(c.wm, c.wd); mjw.com_pos(c.wm, c.wd)
    pick = start(np.arange(N)); down = pick < L0; c.reset(pick, P_, V_); wp.capture_launch(g_.graph); last = np.zeros((N, K), np.float32); s = c.see(); obs = np.c_[s["obs"], last]; good = np.zeros(N); LS = -.5 * np.log(2 * np.pi)
    t0 = time.time(); ends = []; calm = []; kg = b.mass * 9.81
    while time.time() - t0 < hours * 3600:
        if playing(): keep(); log("a game is open: stepping aside after lesson", it); sys.exit(7)
        X, XV, A, LP, R, V, D, Z = [], [], [], [], [], [], [], []; ts = time.time(); ups = []
        if it < 400 or it % 10 == 0: sc.learn(obs)
        for t in range(T):
            x = sc(obs); xv = np.c_[x, lift.astype(np.float32)[:, None]]; mu = pi(x); e = rng.normal(size=mu.shape).astype(np.float32); e[quiet_] = 0; a = mu + np.exp(ls) * e; v = vf(xv)[:, 0]
            c.a.assign(np.clip(a, -3, 3)); c.up.assign((lift * kg).astype(np.float32)); c.tick(); s = c.see(); act = (c.wd.act.numpy() ** 2).mean(1); age += 1
            bad = ~np.isfinite(s["obs"]).all(1) | (np.abs(s["v"]).max(1) > 150) | (np.abs(s["high"]).max(1) > 4) | ~np.isfinite(act); s = {k: np.where(bad.reshape((-1,) + (1,) * (y.ndim - 1)), 0, y) for k, y in s.items()}
            if t == T - 1 and it % 10 == 9: q_ = quiet_ & high_(b, s); g_a = (s["parts"][:, 3:6] - s["parts"][:, :3])[q_, :2] - b.gap[:2]; FEET = np.linalg.norm(g_a, axis=1); LEAN = np.degrees(np.arccos(np.clip(s["up"][q_, 2], -1, 1)))
            r, high = reward(b, s, np.clip(a, -3, 3), last, np.nan_to_num(act)); r[bad] = -.3; last = np.clip(a, -3, 3).astype(np.float32); good = .98 * good + .02 * high; nxt = np.c_[s["obs"], last]; end = age >= LONG; nv = np.zeros(N, np.float32)
            if end.any(): nv[end] = vf(np.c_[sc(nxt[end]), lift[end].astype(np.float32)])[:, 0]
            r = r + GAMMA * nv * (end & ~bad); done = end | bad
            X.append(x); XV.append(xv); A.append(a); LP.append((-.5 * e * e - ls + LS).sum(1)); R.append(r); V.append(v); D.append(done)
            if done.any():
                w = np.flatnonzero(done); won = (good[w] > .6) & ~bad[w]
                for i, k in zip(w, won):
                    if alone[i]: (calm if quiet_[i] else ends).append(bool(k))
                    elif down[i]: lift[i] = max(0, lift[i] - .05) if k else min(LIFT, lift[i] + .015)
                pk = np.full(N, -1); pk[w] = start(w); down[w] = pk[w] < L0; c.reset(pk, P_, V_); wp.capture_launch(g_.graph); s = c.see(); last[w] = 0; age[w] = 0; good[w] = 0; nxt = np.c_[s["obs"], last]
            obs = nxt; ups.append(high.mean())
        t1 = time.time(); nv = vf(np.c_[sc(obs), lift.astype(np.float32)])[:, 0]; R, V, D = np.array(R), np.array(V), np.array(D); adv = np.zeros_like(V); g = 0
        for t in reversed(range(T)): k = 1 - D[t]; d = R[t] + GAMMA * k * (V[t + 1] if t < T - 1 else nv) - V[t]; g = d + GAMMA * LAM * k * g; adv[t] = g
        ret = (adv + V).reshape(-1); adv = adv.reshape(-1)[learns]; ret = ret[learns]; adv = (adv - adv.mean()) / (adv.std() + 1e-6); X, XV, A, LP = (np.concatenate(y)[learns] for y in (X, XV, A, LP)); M = len(X); kl_ = []
        for ep in range(4):
            o = rng.permutation(M)
            for j in range(0, M, M // 4):
                i = o[j:j + M // 4]; mu = pi(X[i], True); sd = np.exp(ls); e = (A[i] - mu) / sd; lp = (-.5 * e * e - ls + LS).sum(1); ratio = np.exp(np.clip(lp - LP[i], -5, 5)); kl = float((ratio - 1 - (lp - LP[i])).mean()); kl_.append(kl); lr = max(2e-5, lr / 1.3) if kl > .02 else min(1e-3, lr * 1.15) if kl < .006 else lr
                w = np.where((ratio * adv[i] <= np.clip(ratio, .8, 1.2) * adv[i]), ratio * adv[i], 0) / len(i); pi.step(pi.back((-w[:, None] * e / sd).astype(np.float32)), lr)
                gl = -(w[:, None] * (e * e - 1)).sum(0) - (.002 if top > .45 else 0); lm = .9 * lm + .1 * gl; lv = .999 * lv + .001 * gl * gl; ls = np.clip(ls - lr * lm / (np.sqrt(lv) + 1e-5), np.log(.05), np.log(top)).astype(np.float32)
                u = vf(XV[i], True)[:, 0]; vf.step(vf.back((2 * (u - ret[i]) / len(i)).astype(np.float32)[:, None]), lr)
        it += 1; seen_ += M
        if len(ends) > 50 and np.mean(ends[-200:]) > .6: top = max(.08, top * FADE)          # it learned to lean on the trembling, which keeps its muscles tense: without it, it fell. So the trembling is taken away slowly
        if it % 10 == 0 or it < 4:
            ends = ends[-400:]; calm = calm[-200:]; keep() if it % 20 == 0 else None
            log(f"lesson {it:5d} feet off by {np.median(FEET) if len(FEET) else 9:.2f} m, leaning {np.median(LEAN) if len(LEAN) else 99:.0f} | {(time.time()-t0)/60:6.1f} min  steps {seen_/1e6:6.1f}M | reward {R.mean()/.03:5.2f} | heads up {np.mean(ups)*100:4.0f}% | gets up with no help {100*np.mean(ends) if ends else 0:4.0f}% of {len(ends)}, without trembling {100*np.mean(calm) if calm else 0:4.0f}% of {len(calm)} | lift still {100*lift[~alone].mean():4.1f}% of its weight, none for {100*(lift[~alone]<=0).mean():3.0f}% | spread {np.exp(ls).mean():.2f} kl {np.mean(kl_):.3f} lr {lr:.0e} | {t1-ts:.1f} s moving, {time.time()-t1:.1f} s learning")
    keep(); log("time is up after lesson", it)


def run(folder, out, hours):
    os.makedirs(out, exist_ok=True); used = 0.; print("training", folder, "for", hours, "hours", flush=True)
    while used < hours * 3600:
        said = False
        while playing():
            if not said: print("waiting:", playing(), "is open", flush=True); said = True
            time.sleep(5)
        t = time.time(); p = subprocess.run([sys.executable, os.path.abspath(__file__), "work", folder, out, str(hours - used / 3600)]); used += time.time() - t
        if p.returncode not in (0, 7): print("stopped with", p.returncode); return p.returncode
    return 0


# ---------------------------------------------------------------- the same controller in the ordinary physics
def trial(j):
    """one fall on the processor, at the game's own step (0.002 s): (stood at the end, seconds until it stood, film)"""
    folder, out, k, secs, film = j; import mujoco; from card import Body, look
    b = Body(folder, step=STEP); m = b.m; d = mujoco.MjData(m); z = load(f"{out}/net.npz"); W = [z[f"p{i}"] for i in range(6)]; mean, sd = z["mean"], np.sqrt(z["var"] + 1e-6); lie = np.load(f"{out}/fallen.npy"); d.qpos[:] = lie[np.random.default_rng(k).integers(len(lie))]; d.act[:] = .02; mujoco.mj_forward(m, d)
    shake = np.random.default_rng(k); last = np.zeros(b.nact, np.float32); turns = np.where(m.jnt_type == 3, 1., 0.); turns[b.root] = -1; use = turns >= 0; nu = m.nu; up = []; F = []; J = np.zeros((nu, m.nv))
    for n in range(int(secs / b.dt)):
        s = look(b, d.qpos[None], d.qvel[None], d.xmat[b.torso].reshape(1, 3, 3), d.xmat[b.pelvis].reshape(1, 3, 3), d.xipos[None, b.head], d.subtree_com[None, 0], d.xpos[None, b.feet], d.xpos[None, b.hands], d.xpos[None, b.torso]); up.append(s["high"][0, 0] > .85 * b.tall)
        x = np.clip((np.r_[s["obs"][0], last] - mean) / sd, -6, 6)
        for i in range(3): x = x @ W[2 * i] + W[2 * i + 1]; x = np.tanh(x) if i < 2 else x
        last = np.clip(x + SHAKE * np.exp(z["ls"]) * shake.normal(size=len(x)), -3, 3); g = b.stand.copy(); g[b.led] = np.clip(b.stand[b.led] + b.reach * last, b.lo, b.hi); g = b.whole(g[None])[0]
        for _ in range(b.sub): mujoco.mju_sparse2dense(J, d.actuator_moment, d.moment_rownnz, d.moment_rowadr, d.moment_colind); H = J * use; d.ctrl[:] = np.clip(.02 + (5 * H @ (d.qpos - g) + .35 * H @ d.qvel) / (np.abs(H) @ np.maximum(turns, 0) + 1e-4), 0, 1); mujoco.mj_step(m, d)
        if film and n % 5 == 0: F.append(d.qpos.copy())
    t = next((i for i in range(len(up)) if np.mean(up[i:i + 50]) > .9), None); return bool(np.mean(up[-100:]) > .9), None if t is None else round(t * b.dt, 1), F


def test(folder, out, n):
    from multiprocessing import Pool
    with Pool(8) as P: R = P.map(trial, [(folder, out, 1000 + k, 12., k < 4) for k in range(n)], 1)
    ok = [r[0] for r in R]; t = [r[1] for r in R if r[0] and r[1] is not None]; print(f"in the ordinary physics, no help: {sum(ok)} of {n} were standing after 12 s; up after {np.median(t) if t else 0:.1f} s in the middle case; {sum(r[1] is not None for r in R)} stood at some point")
    for k, r in enumerate(R[:4]): np.savetxt(f"{out}/film{k}.txt", np.array(r[2]), fmt="%.4f")


def give(folder, out, file):
    """the format is described in native/src/learned.cpp. With <file>.falls: some falls, for native/tune/learned_test.cpp"""
    from card import Body
    b = Body(folder, step=STEP); m = b.m; z = load(f"{out}/net.npz"); W = [z[f"p{i}"] for i in range(6)]; limbs = b.feet + b.hands; name = lambda s: s.encode() + b"\0"
    with open(file, "wb") as f:
        f.write(b"GETUP1\0\0"); f.write(np.array([m.nq, len(b.led), m.nu, len(limbs), len(z["mean"]), W[0].shape[1], W[2].shape[1]], "<i4").tobytes())
        for j in b.led: f.write(name(m.joint(int(j)).name))
        for k in limbs: f.write(name(m.body(k).name))
        for x in (b.stand, b.reach, b.lo, b.hi, b.X0, b.P0, [b.tall, 5, .35, .02]): f.write(np.asarray(x, "<f8").tobytes())
        for x in (z["mean"], np.sqrt(z["var"] + 1e-6), *W): f.write(np.asarray(x, "<f4").tobytes())
    np.savetxt(file + ".falls", np.load(f"{out}/fallen.npy")[:200], fmt="%.8f"); print("wrote", file, os.path.getsize(file) // 1024, "KB")


if __name__ == "__main__":
    how, folder, out, x = sys.argv[1:5]
    sys.exit(run(folder, out, float(x)) if how == "run" else work(folder, out, float(x)) if how == "work" else give(folder, out, x) if how == "give" else test(folder, out, int(x)))
