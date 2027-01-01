#include "arms.h"
#include <algorithm>
#include <cmath>
double LONGQ[7] = {35, 32, 28, 114, -10, -3, -40}, ONEQ[7] = {65, 30, 20, 97, -6, 1, -27};                      // the arm behind a long gun: elbow down, forearm level
using namespace Eigen; using namespace std; typedef Vector3d V3; typedef Matrix3d M3; typedef Matrix<double, 3, 3, RowMajor> RM3;
// hand frame: -y to the fingers, +x to the thumb side, palm on -z (right hand) or +z (left hand)
static const double CLUB_LEN = .62, CLUB_KG = 1.7, GUN_KG = 1.15, D = M_PI / 180;
Arms::Arms(MuscleBody &body, mjModel *model) : b(body), own(model), k(mj_makeData(model)) {
	const char *z[2] = {"r", "l"}; many = mj_name2id(own, mjOBJ_BODY, "low_thirdmc_r") > 0 ? 4 : 2; for (int i = 0; i < many; i++) { const string low = i > 1 ? "low_" : "", s = z[i & 1]; bHand[i] = mj_name2id(own, mjOBJ_BODY, (low + "thirdmc_" + s).c_str()); bShoulder[i] = mj_name2id(own, mjOBJ_BODY, (low + "humerus_" + s).c_str()); for (string n : {"elv_angle_", "shoulder_elv_", "shoulder_rot_", "elbow_flexion_", "pro_sup_", "deviation_", "flexion_"}) armJ[i].push_back(b.jointIndex(low + n + s));
		int h = bHand[i]; m0[i] = own->body_mass[h]; mju_copy3(ip0[i], own->body_ipos + 3 * h); mju_copy3(in0[i], own->body_inertia + 3 * h); mju_copy4(iq0[i], own->body_iquat + 4 * h); }
	jTwist = b.jointIndex("axial_rotation"); jLean = b.jointIndex("flex_extension"); b.extra = this;
}
Arms::~Arms() { b.extra = nullptr; mj_deleteData(k); }
void Arms::take(Weapon w, int s) {
	drop(); if (w == BARE) return; weapon = w; armed = s; int h = bHand[s]; double kg = w == CLUB ? CLUB_KG : gunKg, M = m0[s] + kg; V3 off = V3(0, -.03, s & 1 ? .03 : -.03) + (w == CLUB ? V3(.85, -.5, 0).normalized() * CLUB_LEN * .5 : fore > 0 ? V3(.03, -.10, 0) : V3(.01, -.09, 0));
	own->body_mass[h] = M; for (int j = 0; j < 3; j++) { own->body_ipos[3 * h + j] = (ip0[s][j] * m0[s] + off[j] * kg) / M; own->body_inertia[3 * h + j] = in0[s][j] + kg * (w == CLUB ? CLUB_LEN * CLUB_LEN / 12 : .0012); } own->body_iquat[4 * h] = 1; own->body_iquat[4 * h + 1] = own->body_iquat[4 * h + 2] = own->body_iquat[4 * h + 3] = 0; mj_setConst(own, k);
}
void Arms::drop() { if (weapon == BARE) return; int s = armed, h = bHand[s]; own->body_mass[h] = m0[s]; mju_copy3(own->body_ipos + 3 * h, ip0[s]); mju_copy3(own->body_inertia + 3 * h, in0[s]); mju_copy4(own->body_iquat + 4 * h, iq0[s]); mj_setConst(own, k); weapon = BARE; if (act == AIM || act == FETCH) rest(); }
M3 Arms::hand(int s, const mjData *d) const { return Map<const RM3>(d->xmat + 9 * bHand[s]); }
V3 Arms::grip(int s, const mjData *d) const { return V3(Map<const V3>(d->xpos + 3 * bHand[s])) + hand(s, d) * V3(0, -.03, s & 1 ? .03 : -.03); }
V3 Arms::along(int s, const mjData *d) const { return hand(s, d) * (weapon == CLUB && s == armed ? V3(.85, -.5, 0).normalized() : V3(0, -1, 0)); }
V3 Arms::tip(int s, const mjData *d) const { return grip(s, d) + along(s, d) * (weapon == CLUB && s == armed ? CLUB_LEN * .8 : .07); }
V3 Arms::muzzle() const { return grip(armed) + barrel() * gunMouth; }
M3 Arms::barrel() const { M3 T; double c = cos(tilt), n = sin(tilt); T << c, -n, 0, n, c, 0, 0, 0, 1; return hand(armed, b.d) * T; }      // a rifle's barrel does not lie along the fingers: the grip leans
V3 Arms::aim() const { return barrel() * V3(0, -1, 0); }
static V3 lower(const V3 &d, double t) { V3 up = V3(0, 0, 1) - d * d[2]; double l = up.norm(); if (l < 1e-6) return d; return (d * cos(t) - up / l * sin(t)).normalized(); }
void Arms::rest() {
	const bool was = act != REST, two = act == FETCH || brace; act = REST; twist = lean = 0; if (!alone) { if (was) for (int s : {side, side ^ 1}) if (s == side || two) for (int j : armJ[s]) if (j >= 0) { b.hold[j] = 1; b.wish[j] = 0; } return; }      // the other hands go on with what they do
	b.tipped = 0; b.hold.setOnes(); b.wish.setZero(); b.tremor = 0; b.guard = 1;
}
void Arms::recoil(double Ns) { b.pushes.push_back({bHand[armed], -aim() * (Ns / .02), V3(0, -.03, 0), .02}); }
void Arms::pose(const VectorXd &body, int s, const VectorXd &arm, double tw, double ln) { VectorXd q = body; for (int i = 0; i < 7; i++) if (armJ[s][i] >= 0) q[armJ[s][i]] = arm[i]; q[jTwist] += tw * D; q[jLean] += ln * D; VectorXd keep = b.gv; b.full(q, k->qpos); mj_kinematics(own, k); mj_comPos(own, k); b.gv.swap(keep); gvk = keep; }
// bend the arm until the tip (what 0) or the grip (what 1) is at a point, and the hand points along dir if given. Returns how far short it stayed.
double Arms::reach(int s, VectorXd &q, const V3 &at, int what, const V3 *dir, int rounds, double tw, double ln) {
	VectorXd body(b.n); for (int i = 0; i < b.n; i++) body[i] = b.d->qpos[b.ind[i]]; if (act == AIM) { if (calm.size() != b.n || t < .02) calm = body; calm += .04 * (body - calm); body = calm; } if (act != AIM || fore <= 0) { body[jTwist] = b.qr[jTwist]; body[jLean] = b.qr[jLean]; } vector<double> Jp(3 * own->nv), Jr(3 * own->nv); VectorXd seed = q, home(7); home << 75, 78, 5, 35, 25, 0, 0; if (fore > 0 && s == armed) for (int i = 0; i < 7; i++) home[i] = (brace ? LONGQ : ONEQ)[i]; home *= D; double miss = 9;
	for (int it = 0; it < rounds; it++) {
		pose(body, s, q, tw, ln); V3 p = what ? grip(s, k) : tip(s, k), e = at - p; miss = e.norm(); mj_jac(own, k, Jp.data(), Jr.data(), p.data(), bHand[s]); if (miss > .12) e *= .12 / miss;
		MatrixXd J = MatrixXd::Zero(dir ? 6 : 3, 7); VectorXd r(J.rows()); r.head(3) = e; for (int j = 0; j < own->nv; j++) for (int i = 0; i < 7; i++) if (b.col[j] == armJ[s][i]) for (int c = 0; c < 3; c++) { J(c, i) += Jp[c * own->nv + j] * gvk[j]; if (dir) J(3 + c, i) += .25 * Jr[c * own->nv + j] * gvk[j]; }
		if (dir) { V3 y = -*dir, x = (V3(0, 0, 1) - y * y[2]).normalized(); M3 W; W.col(0) = x; W.col(1) = y; W.col(2) = x.cross(y); M3 E = W * hand(s, k).transpose(); r.tail(3) = .25 * .5 * V3(E(2, 1) - E(1, 2), E(0, 2) - E(2, 0), E(1, 0) - E(0, 1)); }
		MatrixXd A = J.transpose() * J + MatrixXd::Identity(7, 7) * 4e-4; q += A.ldlt().solve(J.transpose() * r + 4e-4 * (dir ? 0.1 : .15) * ((dir ? home : seed) - q)); for (int i = 0; i < 7; i++) if (armJ[s][i] >= 0) { int j = b.ind[armJ[s][i]]; if (own->jnt_limited[j]) q[i] = min(max(q[i], own->jnt_range[2 * j] + .06), own->jnt_range[2 * j + 1] - .06); }
	}
	return miss;
}
double Arms::length() const { return mv.keys.empty() ? 0 : mv.keys.back().t / pace; }
static const double CLOSEST = .36;      // coming in at a run its shoulder never gets nearer to you than this (m)
void Arms::strike(const Move &m, int s, const V3 &at, double pc) {
	mv = m; act = STRIKE; side = s; target = at; pace = pc; t = 0; topSpeed = hitSpeed = behind = 0; nearest = 9; hit = false; touch = -1; haveTip = false; b.guard = 2; for (int o = 0; o < many; o++) { from[o].resize(7); for (int i = 0; i < 7; i++) from[o][i] = armJ[o][i] >= 0 ? b.d->qpos[b.ind[armJ[o][i]]] : 0; }
	coming = false; if (mv.seek && mv.strike >= 0 && mv.strike < (int)mv.keys.size()) { for (int i = 0; i < 7; i++) raw[i] = mv.keys[mv.strike].arm[i]; seek(V3(0, 0, 0), 1e9); }
}
// Bends the pose of the blow so that it reaches the target, from where the shoulder will be by then (lead: how far it still travels)
void Arms::seek(const V3 &lead, double most) {
	Move::Key &h = mv.keys[mv.strike]; int s = side; double sg = s & 1 ? -1 : 1; VectorXd q(7), q1; for (int i = 0; i < 7; i++) q[i] = raw[i] * D; q1 = q; V3 sh = Map<const V3>(b.d->xpos + 3 * bShoulder[s]), ld = lead; { V3 gap = target - sh; gap[2] = 0; double L = ld.norm(), most_ = max(0., gap.norm() - CLOSEST); if (L > most_) ld *= most_ / max(1e-6, L); } V3 at = target - ld, past = at + (at - sh).normalized() * mv.far + V3(0, 0, mv.up); short_ = max(0., (at - sh).norm() - (weapon == CLUB && s == armed ? 1.05 : .72)); reach(s, q1, past, 0, nullptr, 30, sg * h.twist, h.lean);
	for (int i = 0; i < 7; i++) { double want = raw[i] + min(50., max(-50., (q1[i] - q[i]) / D)); h.arm[i] += min(most, max(-most, want - h.arm[i])); }
}
void Arms::runIn() {
	if (act != STRIKE || !mv.seek || mv.strike < 0) return; coming = true; seekIn = 0; Matrix3Xd J(3, own->nv); Matrix<double, 3, Dynamic, RowMajor> Jr(3, own->nv); mj_jacBodyCom(own, b.d, Jr.data(), nullptr, 1); shV = Jr * Map<const VectorXd>(b.d->qvel, own->nv); shV[2] = 0; shWas = Map<const V3>(b.d->xpos + 3 * bShoulder[side]); seek(shV * (.8 * mv.keys[mv.strike].t / pace), 1e9);
}
VectorXd Arms::handTo(int s, const V3 &at) {
	VectorXd q(7); for (int i = 0; i < 7; i++) q[i] = armJ[s][i] >= 0 ? b.d->qpos[b.ind[armJ[s][i]]] : 0; Act was = act; act = STRIKE; reach(s, q, at, 1, nullptr, 6, 0, 0); act = was; return q;
}
VectorXd Arms::point(const V3 &at) {
	target = at; int s = armed; V3 sh = Map<const V3>(b.d->xpos + 3 * bShoulder[s]), dir = (at - sh).normalized(); if (goalQ[s].size() != 7 || t < 0) { goalQ[s].resize(7); goalQ[s] << 80, 110, 15, 30, 10, 0, 0; goalQ[s] *= D; nudge.setZero(); t = 0; }
	for (int i = 0; i < 7; i++) goalQ[s][i] += .06 * (b.d->qpos[b.ind[armJ[s][i]]] - goalQ[s][i]);          // the floor and tired muscles stop it reaching some poses: work from where the arm really is
	V3 g = grip(s), real = (at - muzzle()).normalized(); g += .25 * (sh + dir * .5 + V3(0, 0, max(0., .16 - sh[2] - .5 * dir[2])) - g); aimError = acos(min(1., max(-1., aim().dot(real)))) / D; if (aimError < 40) { nudge += b.dt * 5 * (real - aim()); double L = nudge.norm(); if (L > .7) nudge *= .7 / L; } V3 want = lower((dir + nudge).normalized(), tilt); Act was = act; act = STRIKE; reach(s, goalQ[s], g, 1, &want, 2, 0, 0); act = was; return goalQ[s];
}
double Arms::apart() const { V3 g = grip(armed), o = grip(armed ^ 1); double r = (o - g).norm(); if (fore > 0) r = min(r, (o - g - aim() * fore).norm()); return r; }      // a long gun can be taken by its front end too
void Arms::fetch() {
	if (act == FETCH) return; act = FETCH; side = armed ^ 1; t = 0; b.guard = 2; for (int s = 0; s < many; s++) { from[s].resize(7); goalQ[s].resize(7); for (int i = 0; i < 7; i++) from[s][i] = goalQ[s][i] = armJ[s][i] >= 0 ? b.d->qpos[b.ind[armJ[s][i]]] : 0; }
	goalQ[side][0] = 95 * D; goalQ[side][1] = 50 * D; goalQ[side][3] = 60 * D;                     // round the front of the body, not through it
}
void Arms::aimAt(const V3 &at, bool both) { target = at; brace = both; if (act == AIM) return; act = AIM; b.tipped = 0; side = armed; t = 0; aimError = 90; nudge.setZero(); b.guard = 2; b.tremor = .05; for (int s = 0; s < many; s++) { from[s].resize(7); for (int i = 0; i < 7; i++) from[s][i] = armJ[s][i] >= 0 ? b.d->qpos[b.ind[armJ[s][i]]] : 0; goalQ[s].resize(7); goalQ[s] << 80, 78, 15, 30, 10, 0, 0; if (fore > 0 && s == armed) for (int i = 0; i < 7; i++) goalQ[s][i] = (both ? LONGQ : ONEQ)[i]; goalQ[s] *= D; } goalQ[side ^ 1][3] = 60 * D; }
double ARM[8] = {.30, 1.48, .50, 2.5, .27, 1.35, .60, 1.255};   // wish gain, damping, strength, stiffness, weight, guard, body turn, fastest wish
double FETCHQ[3] = {0, 0, 25};                                              // degrees it turns, leans and tips its shoulders to get at it
double LONG[7] = {.211, .014, -.124, -.02, .544, 1.397, 10.2};                                    // where a long gun is held: ahead of the shoulder, inwards, up; the other hand below the barrel
static const double STRONG[7] = {55, 65, 35, 45, 7, 7, 7};                  // most torque asked of each arm joint (Nm); asking for more only drags the trunk about
static double ease(double x) { x = min(1., max(0., x)); return x * x * x * (10 - 15 * x + 6 * x * x); }
void Arms::track(int s, const VectorXd &q, const VectorXd &v, const VectorXd &a, double kp, double w) {
	kp *= ARM[3]; w *= ARM[4]; b.guard = ARM[5];
	const double hang = armJ[s][1] >= 0 ? min(1., max(.15, sin(max(0., b.d->qpos[b.ind[armJ[s][1]]])))) : 1;      // with the arm hanging down, which way it is raised means next to nothing: not worth waiting for
	double worst = 0; for (int i = 0; i < 7; i++) { int j = armJ[s][i]; if (j < 0) continue; double e = q[i] - b.d->qpos[b.ind[j]], ev = v[i] - b.d->qvel[b.ind[j]], M = b.Mr.rows() == b.n ? max(1e-3, b.Mr(j, j)) : 1, cap = min(400., (act == STRIKE ? mv.strong : 1) * ARM[2] * STRONG[i] / M), acc = min(cap, max(-cap, a[i] + kp * e + ARM[1] * sqrt(kp) * ev)); b.hold[j] = 0; b.H(j, j) += w; b.rhs[j] += w * acc; double fw = act == STRIKE && mv.fast > 0 ? mv.fast : ARM[7]; b.wish[j] = min(fw, max(-fw, v[i] + ARM[0] * sqrt(kp) * e)); if (i < 4) worst = max(worst, fabs(e) * (coming && (i == 0 || i == 2) ? hang : 1)); } if (s == side) behind = worst;
}
void Arms::tasks(MuscleBody &) {
	if (act == REST) return; VectorXd z = VectorXd::Zero(7), q(7), v = z, a = z;
	if (act == FETCH) {                                                      // turns and leans towards the arm that has gone, and reaches across for what it holds
		double u = ease(t / .45), sg = side & 1 ? -1 : 1; V3 g = grip(armed); twist = FETCHQ[0] * -sg * u * D; lean = FETCHQ[1] * u * D; b.tipped = FETCHQ[2] * -sg * u * D; reach(side, goalQ[side], g, 1, nullptr, 3, twist / D, lean / D); track(side, (1 - u) * from[side] + u * goalQ[side], z, z, 170, 3); return;
	}
	if (act == AIM) {
		double u = ease(t / .9); V3 sh = Map<const V3>(b.d->xpos + 3 * bShoulder[side]), dir = (target - sh).normalized(), out = V3(dir[1], -dir[0], 0).normalized() * (side & 1 ? -1 : 1); V3 g = sh + dir * (fore > 0 ? brace ? LONG[0] : .42 : .50) - out * (fore > 0 ? brace ? LONG[1] : -.02 : .05) + V3(0, 0, fore > 0 ? brace ? LONG[2] : -.08 : .03), real = (target - muzzle()).normalized(); aimError = acos(min(1., max(-1., aim().dot(real)))) / D;
		if (double r_ = fore > 0 ? (behind < .16 ? 1. : 0.) : min(1., (.45 - behind) / .29); u > .95 && r_ > 0) { nudge += b.dt * 2.2 * r_ * (real - aim()); double L = nudge.norm(); if (L > .3) nudge *= .3 / L; } V3 want = lower(((target - g).normalized() + nudge).normalized(), tilt); { VectorXd g0 = goalQ[side]; double tw = fore > 0 && brace ? LONG[6] * (side & 1 ? -1 : 1) * u : 0; twist = tw * D; reach(side, goalQ[side], g, 1, &want, 2, tw, 0); double cap = (t < 1 ? 6 : 2) * b.dt; for (int i = 0; i < 7; i++) goalQ[side][i] = g0[i] + min(cap, max(-cap, goalQ[side][i] - g0[i])); } track(side, (1 - u) * from[side] + u * goalQ[side], z, z, 90, 3);
		if (brace && fore > 0) {                                             // the other hand comes up under the barrel from outside, once the gun is level
			int o = side ^ 1; double w = ease((t - LONG[4]) / .8); if (t < LONG[4]) return; V3 h = g + (target - g).normalized() * fore + out * -.03 + V3(0, 0, LONG[3]); if (w < .02) { static const double UP[7] = {95, 72, 15, 30, 40, 0, 0}; for (int i = 0; i < 7; i++) { from[o][i] = b.d->qpos[b.ind[armJ[o][i]]]; goalQ[o][i] = UP[i] * D; } } reach(o, goalQ[o], h, 1, nullptr, 3, twist / D, 0); track(o, (1 - w) * from[o] + w * goalQ[o], z, z, 90, LONG[5]); return; }
		if (brace) { int o = side ^ 1; V3 h = fore > 0 ? V3(grip(side) + (target - grip(side)).normalized() * fore + V3(0, 0, LONG[3])) : V3(grip(side) - V3(0, 0, .04) + out * -.02); reach(o, goalQ[o], h, 1, nullptr, 3, 0, 0); track(o, (1 - u) * from[o] + u * goalQ[o], z, z, fore > 0 ? LONG[4] : 160, fore > 0 ? LONG[5] : 1.5); } return;
	}
	if (coming) {      // still on its way in: where will it be when the blow lands?
		V3 sh = Map<const V3>(b.d->xpos + 3 * bShoulder[side]); V3 now_ = (sh - shWas) / b.dt; shWas = sh; now_[2] = 0; shV += .08 * (now_ - shV); double left = (mv.keys[mv.strike].t - t) / pace; if (left > .08 && ++seekIn % 4 == 0) seek(shV * (.8 * left), 5);
	}
	// smooth curve through the poses, slowed by a lagging arm
	int n = mv.keys.size(); auto K = [&](int i, int c) { return i < 0 ? (c < 7 ? from[side][c] : 0.) : (c < 7 ? mv.keys[i].arm[c] * D : c == 7 ? mv.keys[i].twist : mv.keys[i].lean); }; auto Tm = [&](int i) { return i < 0 ? 0. : mv.keys[i].t; }; int i = 0; while (i < n - 1 && t > Tm(i)) i++;
	double t0 = Tm(i - 1), t1 = Tm(i), h = max(1e-3, t1 - t0), x = min(1., (t - t0) / h), x2 = x * x, x3 = x2 * x; auto slope = [&](int j, int c) { return j < 0 || j >= n - 1 ? 0. : (K(j + 1, c) - K(j - 1, c)) / (Tm(j + 1) - Tm(j - 1)); };
	auto at = [&](int c, double *vv, double *aa) { double A = K(i - 1, c), B = K(i, c), VA = slope(i - 1, c), VB = slope(i, c); if (vv) *vv = ((6 * x2 - 6 * x) * (A - B) / h + (3 * x2 - 4 * x + 1) * VA + (3 * x2 - 2 * x) * VB) * pace; if (aa) *aa = ((12 * x - 6) * (A - B) / h + (6 * x - 4) * VA + (6 * x - 2) * VB) / h * pace * pace; return (2 * x3 - 3 * x2 + 1) * A + (x3 - 2 * x2 + x) * h * VA + (-2 * x3 + 3 * x2) * B + (x3 - x2) * h * VB; };
	for (int c = 0; c < 7; c++) q[c] = at(c, &v[c], &a[c]); double sg = side & 1 ? -1 : 1; twist = ARM[6] * sg * at(7, 0, 0) * D; lean = ARM[6] * at(8, 0, 0) * D; bool blow = i == mv.strike || i == mv.strike + 1; track(side, q, v, a, blow ? 380 : 170, blow ? 3 : 2);
}
void Arms::after() {
	if (act == REST) return; t += b.dt * (act == AIM || act == FETCH ? 1 : pace * min(1., max(.2, 1 - (behind - (weapon == CLUB ? 0.0 : .35)) / (weapon == CLUB ? 0.4 : .8)))); if (act == AIM || act == FETCH) return;
	V3 p = tip(side); if (haveTip) { double v = (p - lastTip).norm() / b.dt; if (t > .1) topSpeed = max(topSpeed, v); V3 e = p - lastTip; double s = min(1., max(0., (target - lastTip).dot(e) / max(1e-9, e.squaredNorm()))), r = (lastTip + s * e - target).norm(); if (weapon == CLUB && side == armed) for (double c = .35; c < .8; c += .15) r = min(r, (grip(side) + along(side) * CLUB_LEN * c - target).norm()); if (coming && !(weapon == CLUB && side == armed)) for (double c = 0; c < .2; c += .08) r = min(r, (grip(side) - along(side) * c - target).norm());      // it comes in close: a forearm across you is a blow too
		if (r < nearest) { nearest = r; hitAt = p; nearT = t; } double ts = mv.strike >= 0 && mv.strike < (int)mv.keys.size() ? mv.keys[mv.strike].t : 0, tb = mv.strike > 0 ? mv.keys[mv.strike - 1].t : 0, te = mv.strike + 1 < (int)mv.keys.size() ? mv.keys[mv.strike + 1].t : 1e9;
		bool in = r < hitRadius + (weapon == CLUB && side == armed ? .04 : 0) && t > .6 * tb + .4 * ts;      // the hand in your outline during the blow itself; what counts is its fastest moment there
		if (!hit && in) { if (touch < 0) touch = t; if (v > hitSpeed) { hitSpeed = v; hitAt = p; } } if (!hit && touch >= 0 && t > ts - .02 && (!in || v < .75 * hitSpeed || t > te)) hit = true; } lastTip = p; haveTip = true;
	if (t > mv.keys.back().t + mv.hold) rest();
}
Move Arms::swipe() { return {{{.50, {-25, 88, -30, 75, 30, 0, -10}, -14, 4}, {.68, {62, 84, 10, 35, 40, 0, -5}, 6, -8}, {.90, {118, 62, 45, 50, 55, 0, 10}, 20, -10}, {1.5, {64, 50, 15, 75, 45, 0, -8}, 0, 0}}, 1}; }
Move Arms::overhead() { return {{{.55, {55, 150, 10, 95, 0, 0, -10}, -6, 10}, {.76, {80, 85, 10, 25, 10, 0, 0}, 4, -14}, {.95, {85, 35, 15, 25, 20, 0, 10}, 8, -20}, {1.6, {64, 50, 15, 75, 45, 0, -8}, 0, 0}}, 1}; }
Move Arms::backhand() { return {{{.45, {125, 80, 50, 110, 60, 0, 10}, 18, 0}, {.64, {60, 82, 10, 35, 30, 0, -5}, 2, -6}, {.85, {-5, 80, -15, 25, 10, 0, -10}, -16, -4}, {1.45, {64, 50, 15, 75, 45, 0, -8}, 0, 0}}, 1}; }
Move Arms::jab() { return {{{.32, {30, 45, 10, 125, 20, 0, 0}, -10, 2}, {.50, {82, 82, 20, 12, 40, 0, 0}, 16, -12}, {.62, {82, 80, 20, 20, 40, 0, 0}, 12, -10}, {1.1, {64, 50, 15, 75, 45, 0, -8}, 0, 0}}, 1}; }
Move Arms::clubSwing() { return {{{.65, {5, 125, -25, 110, 0, -8, -10}, -16, 8}, {.90, {72, 88, 10, 30, 25, 15, 0}, 6, -12}, {1.12, {118, 45, 40, 40, 40, 20, 5}, 20, -16}, {1.8, {64, 50, 15, 75, 45, 0, -8}, 0, 0}}, 1}; }
