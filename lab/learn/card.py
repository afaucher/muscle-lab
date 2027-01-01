"""Thousands of copies of one body on the graphics card, each worked by its own muscles (MuJoCo Warp).

The controller says where the joints should be. The muscles get there by reflex: a muscle that is longer than it
would be in the wanted pose, or is being stretched, pulls. The same rule runs at every step of the physics, for any body.
"""
import os
import numpy as np, mujoco, warp as wp, mujoco_warp as mjw
HERE = os.path.dirname(os.path.abspath(__file__)); GODOT = os.path.join(HERE, "..", "..", "godot")
wp.config.quiet = True
G = 9.81
FINGERS = ("mcp", "pm", "md", "cmc", "mp_", "ip_")


class Body:
    """what the learner needs to know of a body, read from its own model: nothing here is about one body in particular"""
    def __init__(s, folder, step=.004, control=.02):
        m = s.m = mujoco.MjModel.from_binary_path(os.path.join(folder, "demon.mjb")); s.folder = folder
        m.opt.timestep = step; s.sub = int(round(control / step)); s.dt = control
        # the same preparation as MuscleBody::prepare in the game: who touches the floor, and how it grips
        m.dof_armature[3:6] = np.maximum(m.dof_armature[3:6], .15)
        for g in range(m.ngeom):
            b = m.body(m.geom_bodyid[g]).name; n = m.geom(g).name
            grips = any(t in b for t in ("ulna", "radius", "mc_", "thumb", "ph")); foot = n.startswith(("foot_col", "bofoot_col"))
            floor = m.geom_type[g] == mujoco.mjtGeom.mjGEOM_PLANE or (m.geom_bodyid[g] == 0 and m.geom_group[g] == 0); part = m.geom_group[g] == 4 and not foot
            m.geom_contype[g] = foot or part; m.geom_conaffinity[g] = floor
            if foot or floor or part: m.geom_condim[g] = 3; m.geom_friction[g, 0] = .35 if floor or (part and not grips) else .9
        assert (m.jnt_type >= 2).all(), "only slides and hinges: joint number = place in qpos"
        s.dep = {int(m.eq_obj1id[e]): e for e in range(m.neq)}; free = [j for j in range(m.njnt) if j not in s.dep]
        name = lambda j: m.joint(j).name
        s.root = [j for j in free if name(j).startswith("root")]; s.finger = [j for j in free if name(j).replace("low_", "").startswith(FINGERS)]
        s.led = np.array([j for j in free if j not in s.root and j not in s.finger])          # the joints the controller leads
        stand = np.loadtxt(os.path.join(folder, "stand.txt")).ravel(); q = m.qpos0.copy(); q[free] = stand; s.stand = s.whole(q[None])[0]
        d = s.d = mujoco.MjData(m); d.qpos[:] = s.stand; mujoco.mj_forward(m, d)
        body = lambda n: mujoco.mj_name2id(m, mujoco.mjtObj.mjOBJ_BODY, n)
        s.torso, s.head, s.pelvis = body("torso"), body("head"), body("pelvis")
        s.feet = [body("calcn_r"), body("calcn_l"), body("toes_r"), body("toes_l")]
        s.hands = [k for k in (body(p + "thirdmc" + z) for p in ("", "low_") for z in ("_r", "_l")) if k > 0]
        s.mass = float(m.body_mass.sum()); s.X0 = d.xmat[s.torso].reshape(3, 3).copy(); s.P0 = d.xmat[s.pelvis].reshape(3, 3).copy()
        s.tall = float(d.xipos[s.head][2]); s.com = float(d.subtree_com[0][2]); s.ankle = float(d.xpos[s.feet[0]][2]); s.toe = float(d.xpos[s.feet[2]][2])
        s.gap = d.xpos[s.feet[1]] - d.xpos[s.feet[0]]          # left foot from right foot when it stands
        lo, hi = m.jnt_range[s.led].T; s.lo, s.hi = np.where(m.jnt_limited[s.led] == 1, lo, -1.), np.where(m.jnt_limited[s.led] == 1, hi, 1.)
        s.reach = np.clip((s.hi - s.lo) / 2, .15, 1.2)                                         # how far one unit of the controller's wish moves a joint
        s.nobs = 2 * len(s.led) + 15 + 3 * (4 + len(s.hands)) + 4; s.nact = len(s.led)

    def whole(s, Q):
        """fill in the joints that only follow others"""
        m = s.m; Q = np.array(Q, float)
        for e in range(m.neq):
            j, k, c = m.eq_obj1id[e], m.eq_obj2id[e], m.eq_data[e]; u = Q[:, k] - m.qpos0[k] if k >= 0 else 0.
            Q[:, j] = m.qpos0[j] + c[0] + u * (c[1] + u * (c[2] + u * (c[3] + u * c[4])))
        return Q


@wp.kernel
def k_goal(a: wp.array2d(dtype=wp.float32), led: wp.array(dtype=int), base: wp.array(dtype=wp.float32), reach: wp.array(dtype=wp.float32), lo: wp.array(dtype=wp.float32), hi: wp.array(dtype=wp.float32), goal: wp.array2d(dtype=wp.float32)):
    w, i = wp.tid(); j = led[i]
    goal[w, j] = wp.clamp(base[j] + reach[i] * a[w, i], lo[i], hi[i])


@wp.kernel
def k_follow(j1: wp.array(dtype=int), j2: wp.array(dtype=int), c: wp.array2d(dtype=wp.float32), q0: wp.array(dtype=wp.float32), goal: wp.array2d(dtype=wp.float32)):
    w, e = wp.tid(); k = j2[e]; u = float(0.)
    if k >= 0: u = goal[w, k] - q0[k]
    goal[w, j1[e]] = q0[j1[e]] + c[e, 0] + u * (c[e, 1] + u * (c[e, 2] + u * (c[e, 3] + u * c[e, 4])))


@wp.kernel
def k_reflex(J: wp.array2d(dtype=wp.float32), col: wp.array2d(dtype=int), adr: wp.array2d(dtype=int), nnz: wp.array2d(dtype=int), q: wp.array2d(dtype=wp.float32), v: wp.array2d(dtype=wp.float32), goal: wp.array2d(dtype=wp.float32), turns: wp.array(dtype=wp.float32), kp: float, kd: float, rest: float, ctrl: wp.array2d(dtype=wp.float32)):
    w, i = wp.tid(); a = adr[w, i]; e = float(0.); dv = float(0.); size = float(1e-4)
    for r in range(nnz[w, i]):
        j = col[w, a + r]; g = J[w, a + r]
        if turns[j] < 0.: continue                    # the root is not a joint that muscles hold
        e += g * (q[w, j] - goal[w, j]); dv += g * v[w, j]; size += wp.abs(g) * turns[j]
    ctrl[w, i] = wp.clamp(rest + (kp * e + kd * dv) / size, 0., 1.)


@wp.kernel
def k_lift(up: wp.array(dtype=wp.float32), body: int, f: wp.array2d(dtype=wp.spatial_vector)):
    w = wp.tid(); f[w, body] = wp.spatial_vector(0., 0., up[w], 0., 0., 0.)


@wp.kernel
def k_reset(pick: wp.array(dtype=int), PQ: wp.array2d(dtype=wp.float32), PV: wp.array2d(dtype=wp.float32), q: wp.array2d(dtype=wp.float32), v: wp.array2d(dtype=wp.float32), warm: wp.array2d(dtype=wp.float32)):
    w, j = wp.tid()
    if pick[w] >= 0: q[w, j] = PQ[pick[w], j]; v[w, j] = PV[pick[w], j]; warm[w, j] = 0.


@wp.kernel
def k_slack(pick: wp.array(dtype=int), act: wp.array2d(dtype=wp.float32)):
    w, i = wp.tid()
    if pick[w] >= 0: act[w, i] = .02


class Crowd:
    """N copies of a body on the card"""
    def __init__(s, body, N, kp=5., kd=.35, rest=.02):
        s.b, s.N = body, N; m = body.m; A = lambda x, t=wp.float32: wp.array(np.asarray(x), dtype=t)
        s.wm = mjw.put_model(m); s.wd = mjw.put_data(m, body.d, nworld=N, nconmax=64, njmax=460)
        s.wm.opt.warn_overflow = 0
        s.led, s.base, s.reach, s.lo, s.hi = A(body.led, int), A(body.stand), A(body.reach), A(body.lo), A(body.hi)
        s.j1, s.j2, s.c, s.q0 = A(m.eq_obj1id, int), A(m.eq_obj2id, int), A(m.eq_data[:, :5]), A(m.qpos0)
        t = np.where(m.jnt_type == 3, 1., 0.); t[body.root] = -1; s.turns = A(t)
        s.a = wp.zeros((N, body.nact), dtype=wp.float32); s.goal = A(np.tile(body.stand, (N, 1))); s.up = wp.zeros(N, dtype=wp.float32); s.pick = wp.zeros(N, dtype=int)
        s.gain = (kp, kd, rest); s.steps_ = None

    def tick(s):
        """one control step: the wish becomes a pose, then the reflexes and the physics a few times"""
        if s.steps_ is None:
            with wp.ScopedCapture() as c: s._tick()
            s.steps_ = c.graph
        else: wp.capture_launch(s.steps_)

    def _tick(s):
        b, d, N = s.b, s.wd, s.N
        wp.launch(k_goal, (N, b.nact), [s.a, s.led, s.base, s.reach, s.lo, s.hi], [s.goal]); wp.launch(k_follow, (N, b.m.neq), [s.j1, s.j2, s.c, s.q0], [s.goal]); wp.launch(k_lift, N, [s.up, b.torso], [d.xfrc_applied])
        for _ in range(b.sub):
            wp.launch(k_reflex, (N, b.m.nu), [d.actuator_moment, d.moment_colind, d.moment_rowadr, d.moment_rownnz, d.qpos, d.qvel, s.goal, s.turns, *s.gain], [d.ctrl]); mjw.step(s.wm, d)

    def reset(s, pick, PQ, PV):
        """pick: for each copy, the row of the pool it starts again from, or -1. Call forward() after."""
        s.pick.assign(pick.astype(np.int32)); wp.launch(k_reset, (s.N, s.b.m.nv), [s.pick, PQ, PV], [s.wd.qpos, s.wd.qvel, s.wd.qacc_warmstart]); wp.launch(k_slack, (s.N, s.b.m.nu), [s.pick], [s.wd.act])

    def see(s):
        """what every copy is like now (numpy)"""
        d, b = s.wd, s.b; q, v = d.qpos.numpy(), d.qvel.numpy(); X = d.xquat.numpy(); P = d.xpos.numpy(); return look(b, q, v, turned(X[:, b.torso]), turned(X[:, b.pelvis]), d.xipos.numpy()[:, b.head], d.subtree_com.numpy()[:, 0], P[:, b.feet], P[:, b.hands], P[:, b.torso])


def turned(q):
    """turning matrices from quaternions (w, x, y, z)"""
    w, x, y, z = q.T; return np.stack([1 - 2 * (y * y + z * z), 2 * (x * y - w * z), 2 * (x * z + w * y), 2 * (x * y + w * z), 1 - 2 * (x * x + z * z), 2 * (y * z - w * x), 2 * (x * z - w * y), 2 * (y * z + w * x), 1 - 2 * (x * x + y * y)], 1).reshape(-1, 3, 3)


def look(b, q, v, X, PX, head, com, feet, hands, chest):
    """the numbers a controller may see, all from the body's own point of view, and those the reward is made of"""
    R = X @ b.X0.T; PR = PX @ b.P0.T; loc = lambda p: np.einsum("nij,nkj->nki", R.transpose(0, 2, 1), p - chest[:, None]).reshape(len(q), -1)
    up, pup = R[:, 2], PR[:, 2]; turn = np.einsum("nji,nj->ni", R, wturn(q, v)); go = np.einsum("nji,nj->ni", R, v[:, :3])
    mid = feet.mean(1); off = np.einsum("nji,nj->ni", R, com - mid)
    seen = dict(q=q[:, b.led] - b.stand[b.led], v=v[:, b.led], up=up, pup=pup, turn=turn, go=go, off=off, parts=np.c_[loc(feet), loc(hands)], high=np.c_[head[:, 2], com[:, 2], feet[:, :2, 2].mean(1), chest[:, 2]])
    seen["obs"] = np.c_[seen["q"], seen["v"] * .1, up, pup, turn * .2, go * .5, off * 2, seen["parts"], seen["high"]]          # the last wish is added by the learner
    seen["dist"] = np.linalg.norm(com[:, :2] - mid[:, :2], axis=1); seen["com"] = com; seen["feet"] = feet; seen["stands"] = up[:, 2]; return seen


def wturn(q, v):
    """turning speed of the trunk's root in the world's axes, from its three hinges in a row (z, y, x)"""
    cz, sz, cy, sy = np.cos(q[:, 3]), np.sin(q[:, 3]), np.cos(q[:, 4]), np.sin(q[:, 4]); z, y, x = v[:, 3], v[:, 4], v[:, 5]
    return np.c_[-sz * y + cz * cy * x, cz * y + sz * cy * x, z - sy * x]
