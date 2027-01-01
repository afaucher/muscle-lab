#include "muscle_body.h"
#include <algorithm>
#include <cmath>
#include <cstring>
using namespace std; using namespace Eigen;
typedef Matrix<double, 3, 3, RowMajor> RM3; typedef Vector3d V3; typedef Matrix3d M3;
static string nameOf(const mjModel *m, int t, int i) { const char *s = mj_id2name(m, t, i); return s ? s : ""; }
static bool isFoot(const string &s) { return s.rfind("foot_col", 0) == 0 || s.rfind("bofoot_col", 0) == 0; }
static M3 rot(const double *p) { return Map<const RM3>(p); }
static V3 turn(const M3 &R, const M3 &R0) { M3 E = R0 * R.transpose(); return .5 * V3(E(2, 1) - E(1, 2), E(0, 2) - E(2, 0), E(1, 0) - E(0, 1)); }

double MuscleBody::offLine(double to) const { M3 R = rot(d->xmat + 9 * bPelvis) * pelvis0.transpose(); double e = to - atan2(R(1, 0), R(0, 0)); return atan2(sin(e), cos(e)); }
static double beyond(double e, double dead = .26) {                         // rad: turned less than this off its line, a runner just runs on
	 return e > dead ? e - dead : e < -dead ? e + dead : 0; }
void MuscleBody::prepare(mjModel *m, double mu) {
	for (int j = 3; j < 6; j++) m->dof_armature[j] = std::max(m->dof_armature[j], .15);          // the body's turn is three hinges in a row, which line up when it lies on its side: a little extra inertia keeps that harmless
	for (int g = 0; g < m->ngeom; g++) {
		string gb = nameOf(m, mjOBJ_BODY, m->geom_bodyid[g]); bool grips = false; for (const char *t : {"ulna", "radius", "mc_", "thumb", "ph"}) grips |= gb.find(t) != string::npos; bool foot = isFoot(nameOf(m, mjOBJ_GEOM, g)), floor = m->geom_type[g] == mjGEOM_PLANE || (m->geom_bodyid[g] == 0 && m->geom_group[g] == 0), body = m->geom_group[g] == 4 && !foot;
		m->geom_contype[g] = foot || body; m->geom_conaffinity[g] = floor;
		if (foot || floor || body) { m->geom_condim[g] = 3; m->geom_friction[3 * g] = floor ? .35 : body && !grips ? .35 : mu; }   // MuJoCo takes the larger of the two: feet, forearms and hands grip, the wet rest of it slides.
	}
}
MuscleBody::~MuscleBody() { if (d) mj_deleteData(d); if (x) mj_deleteData(x); }
// A runner's feet also resist being twisted on the spot, as a sole does: on his toes alone he spun on them and turned off his line.
// Only while he runs: with it always on, getting up off the floor fell from 29 tries in 60 to 2.
void MuscleBody::grip(bool twist) { if (twist == gripping) return; gripping = twist; for (int g : foot) condims[g] = twist ? 4 : 3; }
bool MuscleBody::init(const mjModel *model) {
	given = model; own = *model; condims.assign(model->geom_condim, model->geom_condim + model->ngeom); own.geom_condim = condims.data(); m = &own; d = mj_makeData(m); x = mj_makeData(m); if (!d || !x) return false;
	nv = m->nv; nu = m->nu; sub = (int)lround(dt / m->opt.timestep);
	dep.assign(m->njnt, -1); for (int e = 0; e < m->neq; e++) dep[m->eq_obj1id[e]] = e;
	for (int j = 0; j < m->njnt; j++) if (dep[j] < 0) ind.push_back(j);
	n = ind.size(); col.assign(nv, -1); gv = VectorXd::Zero(nv); for (int k = 0; k < n; k++) { col[ind[k]] = k; gv[ind[k]] = 1; }
	for (int r = 0; r < 4; r++) for (int j = 0; j < nv; j++) if (dep[j] >= 0) { int j2 = m->eq_obj2id[dep[j]]; if (j2 >= 0) col[j] = col[j2]; }
	isRoot.assign(n, 0); for (int k = 0; k < n; k++) isRoot[k] = nameOf(m, mjOBJ_JOINT, ind[k]).rfind("root", 0) == 0;
	for (int g = 0; g < m->ngeom; g++) if (isFoot(nameOf(m, mjOBJ_GEOM, g))) foot.push_back(g);
	auto B = [&](const char *s) { return mj_name2id(m, mjOBJ_BODY, s); };
	bTorso = B("torso"); bHead = B("head"); bCal[0] = B("calcn_r"); bCal[1] = B("calcn_l"); bTal[0] = B("talus_r"); bTal[1] = B("talus_l");
	health = VectorXd::Ones(nu); stun = VectorXd::Zero(nu); hold = VectorXd::Ones(n); noise = VectorXd::Zero(nu); wish = VectorXd::Zero(n); seized = VectorXd::Zero(nu); a = VectorXd::Zero(nu); Mr.resize(n, n); H.resize(n, n); rhs.resize(n);
	return bTorso > 0 && bCal[0] > 0;
}
int MuscleBody::jointIndex(const string &s) const { int j = mj_name2id(m, mjOBJ_JOINT, s.c_str()); if (j < 0 || dep[j] >= 0) return -1; return col[j]; }
void MuscleBody::full(const VectorXd &qi, double *q) {
	for (int j = 0; j < nv; j++) q[j] = m->qpos0[j];
	for (int k = 0; k < n; k++) q[ind[k]] = qi[k];
	for (int e = 0; e < m->neq; e++) {
		int j = m->eq_obj1id[e], j2 = m->eq_obj2id[e]; const mjtNum *c = m->eq_data + mjNEQDATA * e;
		if (j2 < 0) { q[j] = m->qpos0[j] + c[0]; gv[j] = 0; continue; }
		double u = q[j2] - m->qpos0[j2]; q[j] = m->qpos0[j] + c[0] + u * (c[1] + u * (c[2] + u * (c[3] + u * c[4]))); gv[j] = gv[j2] * (c[1] + u * (2 * c[2] + u * (3 * c[3] + u * 4 * c[4])));
	}
}
void MuscleBody::fwd(const VectorXd &q) { full(q, d->qpos); mj_forward(m, d); }
double MuscleBody::low(int g) const {
	const double *z = m->geom_size + 3 * g, *R = d->geom_xmat + 9 * g;
	switch (m->geom_type[g]) {
		case mjGEOM_SPHERE: return z[0];
		case mjGEOM_CAPSULE: return z[0] + z[1] * fabs(R[8]);
		case mjGEOM_ELLIPSOID: return sqrt(pow(z[0] * R[6], 2) + pow(z[1] * R[7], 2) + pow(z[2] * R[8], 2));
	}
	return 0;
}
void MuscleBody::place(VectorXd &q) {
	mju_zero(d->qvel, nv); fwd(q); double l = 1e9; for (int g : foot) l = min(l, d->geom_xpos[3 * g + 2] - low(g));
	q[jointIndex("root_z")] -= l - .0005; fwd(q);
}
void MuscleBody::flat(VectorXd &q) {
	const char *G[2] = {"foot_col1_", "bofoot_col2_"}, *J[2] = {"ankle_angle_", "mtp_angle_"}, *Z[2] = {"r", "l"};
	for (int it = 0; it < 12; it++) {
		fwd(q);
		for (int z = 0; z < 2; z++) for (int k = 0; k < 2; k++) {
			int g = mj_name2id(m, mjOBJ_GEOM, (string(G[k]) + Z[z]).c_str()), i = jointIndex(string(J[k]) + Z[z]);
			auto f = [&]() { const double *R = d->geom_xmat + 9 * g; return R[8] * (R[5] > 0 ? -1. : 1.); };
			double z0 = f(); VectorXd q1 = q; q1[i] += .01; fwd(q1); double s = (f() - z0) / .01; q[i] -= fabs(s) > .1 ? clamp(z0 / s, -.1, .1) : 0; fwd(q);
		}
	}
	place(q);
}
double MuscleBody::weightAhead() { return d->subtree_com[1] - .5 * (d->xpos[3 * bTal[0] + 1] + d->xpos[3 * bTal[1] + 1]); }
VectorXd MuscleBody::start(VectorXd q) {
	run = wantRun = false; endStop(); slowed = 0; steady = 9; thrown.setZero(); hurried = false; for (auto &k : usedTo) for (V2 &u : k) u.setZero();
	int i = jointIndex("root_rx");
	for (int it = 0; it < 8; it++) {
		flat(q); if (fabs(weightAhead() + .045) < .002) break;
		q[i] += 1e-3; fwd(q); double a0 = weightAhead(); q[i] -= 1e-3; fwd(q); double a1 = weightAhead(); q[i] -= clamp((a1 + .045) / ((a0 - a1) / 1e-3), -.1, .1);
	}
	flat(q); mju_zero(d->act, m->na); mju_zero(d->qacc_warmstart, nv); d->time = 0; qr = q; com0 = Map<V3>(d->subtree_com);
	for (int k = 0; k < 2; k++) { feetP[k] = Map<V3>(d->xpos + 3 * bCal[k]); feetR[k] = rot(d->xmat + 9 * bCal[k]); }
	double mn[2] = {1e9, 1e9}, mx[2] = {-1e9, -1e9};
	for (int g : foot) for (int s = -1; s < 2; s += 2) for (int k = 0; k < 2; k++) { double p = d->geom_xpos[3 * g + k] + (m->geom_type[g] == mjGEOM_CAPSULE ? s * d->geom_xmat[9 * g + 3 * k + 2] * m->geom_size[3 * g + 1] : 0); mn[k] = min(mn[k], p); mx[k] = max(mx[k], p); }
	lo[0] = mn[0] - .01; lo[1] = mn[1] - .015; hi[0] = mx[0] + .01; hi[1] = mx[1] + .015;
	double cx = 0; for (int g : foot) cx += d->geom_xpos[3 * g] / foot.size(); support = V3(cx, d->subtree_com[1], 0); torso0 = rot(d->xmat + 9 * bTorso); bPelvis = mj_name2id(m, mjOBJ_BODY, "pelvis"); pelvis0 = rot(d->xmat + 9 * bPelvis);
	for (int k = 0; k < 2; k++) {
		double a[2] = {1e9, 1e9}, b[2] = {-1e9, -1e9}; const char *z = k ? "_l" : "_r";
		for (int g : foot) { string s = nameOf(m, mjOBJ_GEOM, g); if (s.substr(s.size() - 2) != z || m->geom_type[g] != mjGEOM_CAPSULE) continue; for (int e = -1; e < 2; e += 2) for (int j = 0; j < 2; j++) { double p = d->geom_xpos[3 * g + j] + e * d->geom_xmat[9 * g + 3 * j + 2] * m->geom_size[3 * g + 1]; a[j] = min(a[j], p); b[j] = max(b[j], p); } }
		V2 c0(.5 * (a[0] + b[0]), .5 * (a[1] + b[1])); offC[k] = c0 - feetP[k].head<2>(); boxLo[k] = V2(a[0], a[1]) - c0; boxHi[k] = V2(b[0], b[1]) - c0; flatR[k] = feetR[k];
	}
	flatZ = .5 * (feetP[0][2] + feetP[1][2]); comZ = com0[2]; mode = STAND; gather = 0; heading = 0; clock = 0; steps = 0; going = moved = catching = false; tilt = swayed = bent = pitch = tall = 0; bare = 0; plant[0] = plant[1] = true; len = 0;
	y.resize(0); lamF.resize(0); yw.resize(0); copWant.setZero(); cop0.setZero(); cop1.setZero(); clock = 0; worst = 0; active = true; pushes.clear(); comerr.setZero(); return q;
}
static double yawOf(const M3 &R, const M3 &R0); static Vector2d clipHull(const vector<Vector2d> &pts, const Vector2d &p);
void MuscleBody::hit(const V3 &at, const V3 &dir, double Ns) { V3 r = at - V3(Map<V3>(d->subtree_com)); if (r[2] > 0) r[2] += .1; reel += r.cross(dir) * Ns * .05; double L = reel.norm(); if (L > .5) reel *= .5 / L; }
void MuscleBody::adopt() {
	track.on = false;
	mj_forward(m, d); M3 T = rot(d->xmat + 9 * bPelvis) * pelvis0.transpose(); V3 side = T * V3(1, 0, 0); heading = atan2(side[1], side[0]);      // which way it faces, from its hips
	for (int k = 0; k < 2; k++) { const double *c = d->xpos + 3 * bCal[k]; feetP[k] = V3(c[0], c[1], flatZ); feetR[k] = Eigen::AngleAxisd(yawOf(rot(d->xmat + 9 * bCal[k]), flatR[k]), V3::UnitZ()).toRotationMatrix() * flatR[k]; plant[k] = true; }
	V3 com = Map<V3>(d->subtree_com); settle(com); moved = true; active = true; gather = gatherSteps; com0[2] = comZ; y.resize(0); lamF.resize(0); yw.resize(0); steps = 0; bare = 0; hold.setOnes(); wish.setZero(); tremor = 0; guard = 1; copWant = V2(support[0], support[1]);
}
void MuscleBody::bear() {                                                    // call after adopt(): keep the hands where they are and lean on them
	const char *z[2] = {"_r", "_l"}; for (int s = 0; s < nHands(); s++) { const string lo = s > 1 ? "low_" : ""; bHandB[s] = mj_name2id(m, mjOBJ_BODY, (lo + "thirdmc" + z[s % 2]).c_str()); handP[s] = Map<V3>(d->xpos + 3 * bHandB[s]); handG[s].clear(); for (const char *n : {"2mcskin_coll", "3mcskin_coll", "4mcski", "5mcskin", "proxph2_coll", "proxph3_coll", "proxph4_coll", "midph3_coll", "midph2_coll"}) { int g = mj_name2id(m, mjOBJ_GEOM, (lo + n + z[s % 2]).c_str()); if (g >= 0) handG[s].push_back(g); } }
	for (int s = 0; s < 2; s++) { int t_ = mj_name2id(m, mjOBJ_BODY, s ? "toes_l" : "toes_r"); V3 toe = Map<V3>(d->xpos + 3 * t_), off = rot(d->xmat + 9 * bCal[s]).transpose() * (toe - V3(Map<V3>(d->xpos + 3 * bCal[s]))), h = toe - feetR[s] * off; feetP[s] = V3(h[0], h[1], flatZ); }      // on tiptoe: the toes stay and the heels come down behind them
	Vector2d mid = .5 * (centre(0) + centre(1)); support = V3(mid[0], mid[1], 0);
	bearR = rot(d->xmat + 9 * bTorso); hands = true; for (bool &f : handFree) f = false; tall = d->subtree_com[2]; stance.resize(0);
}
VectorXd MuscleBody::squat(double knee, double &p, double &height) {
	VectorXd q = qr, keep = gv; const char *z[2] = {"_r", "_l"}; double an = min(.45, .42 * knee); int rx = jointIndex("root_rx"); auto K = [&](const char *n, int k) { return jointIndex(string(n) + z[k]); }; double a0 = qr[K("ankle_angle", 0)];
	auto look = [&](double tilt) { for (int k = 0; k < 2; k++) { q[K("knee_angle", k)] = knee; q[K("ankle_angle", k)] = a0 + an; q[K("hip_flexion", k)] = qr[K("hip_flexion", k)] + knee - an + tilt; } q[rx] = qr[rx] + tilt; vector<double> tmp(nv); full(q, x->qpos); mj_kinematics(m, x); mj_comPos(m, x); return x->subtree_com[1] - .5 * (x->xpos[3 * bTal[0] + 1] + x->xpos[3 * bTal[1] + 1]) + .05; };  // wants the weight 5 cm ahead of the ankles
	double l = -.4, h = 1.5; for (int i = 0; i < 30; i++) { p = .5 * (l + h); if (look(p) > 0) l = p; else h = p; } look(p); height = x->subtree_com[2] - .5 * (x->xpos[3 * bCal[0] + 2] + x->xpos[3 * bCal[1] + 2]) + flatZ; gv = keep; return q;
}
MatrixXd MuscleBody::reduce(const vector<double> &jac, int rows) const { MatrixXd R = MatrixXd::Zero(rows, n); for (int j = 0; j < nv; j++) if (col[j] >= 0 && gv[j]) for (int r = 0; r < rows; r++) R(r, col[j]) += jac[r * nv + j] * gv[j]; return R; }
void MuscleBody::addTask(const MatrixXd &K, const VectorXd &acc, double w) { H.noalias() += w * K.transpose() * K; rhs.noalias() += w * K.transpose() * acc; }
// What a point of the body does by itself when no joint changes speed: a swinging shin takes its foot round in a curve. A wish for an acceleration is a wish for the rest.
static V3 swinging(const mjModel *m, mjData *d, int b, const double *at, bool turning = false) { vector<double> J(3 * m->nv); mj_jacDot(m, d, turning ? nullptr : J.data(), turning ? J.data() : nullptr, at, b); V3 r = V3::Zero(); for (int i = 0; i < 3; i++) for (int j = 0; j < m->nv; j++) r[i] += J[i * m->nv + j] * d->qvel[j]; return r; }
static V3 swingingWeight(const mjModel *m, mjData *d) { V3 r = V3::Zero(); double M = 0; for (int b = 1; b < m->nbody; b++) if (m->body_mass[b] > 0) { r += m->body_mass[b] * swinging(m, d, b, d->xipos + 3 * b); M += m->body_mass[b]; } return r / M; }
void MuscleBody::tick(const VectorXd &qt, double drop) {
	grip(run); mj_forward(m, d); begun = true;      // in full: the plans read how hard the feet press. drive() then carries on from here instead of working the same step out again
	if (!active) { for (int i = 0; i < nu; i++) d->ctrl[i] = seized[i]; a = seized; }
	else {
		VectorXd qi(n), vi(n), tmp(nv); for (int k = 0; k < n; k++) { qi[k] = d->qpos[ind[k]]; vi[k] = d->qvel[ind[k]]; } full(qi, tmp.data());
		Map<VectorXd> qv(d->qvel, nv); auto lim = [](V3 v, double l) { return V3(v.cwiseMax(-l).cwiseMin(l)); };
		H.setZero(); rhs.setZero(); vector<double> Jp(3 * nv), Jr(3 * nv);
		auto mul = [&](const vector<double> &K) { V3 r = V3::Zero(); for (int i = 0; i < 3; i++) for (int j = 0; j < nv; j++) r[i] += K[i * nv + j] * d->qvel[j]; return r; };
		mj_jacSubtreeCom(m, d, Jp.data(), 0); V3 com = Map<V3>(d->subtree_com), vc = mul(Jp); MatrixXd Jcom = reduce(Jp, 3); double h = max(.4, com[2]), w2 = 9.81 / h;
		if (track.on) trackTasks(com, vc, Jcom); else {
		clock += dt; steady += dt; if (mode == STAND && !hands) { if (autostep) shouldStep(com, vc, sqrt(w2)); else if (moved) { Vector2d xi = com.head<2>() + vc.head<2>() / sqrt(w2); vector<Vector2d> q; corners(0, q, .012); corners(1, q, .012); copWant = clipHull(q, xi + kcp * (xi - Vector2d(support[0], support[1]))); } } if (run) planRun(com, vc); else if (mode != STAND) plan(com, vc, sqrt(w2));
		M3 turnR = Eigen::AngleAxisd(heading, V3::UnitZ()).toRotationMatrix();
		for (int k = 0; k < 2; k++) {
			int b = bCal[k]; mj_jacBody(m, d, Jp.data(), Jr.data(), b); V3 p = Map<V3>(d->xpos + 3 * b);
			if (plant[k] && run) {                                              // landing on the front of the foot is fine, and so is the heel coming up as it pushes off
				double soft = clock < .6 * stride.stance ? 1 : max(.05, 1 - (clock / stride.stance - .6) / .4); MatrixXd K = reduce(Jp, 3); V3 e = feetP[k] - p, v_ = mul(Jp), own = swinging(m, d, b, d->xpos + 3 * b); addTask(K.topRows(2), (lim(100 * e, 20) - 20 * v_ - own).head<2>(), 300); addTask(K.bottomRows(1), Eigen::Matrix<double, 1, 1>(clamp(stride.heelDown * 10 * e[2] - 12 * v_[2], -12., 12.) - own[2]), 20 * soft); addTask(reduce(Jr, 3), -20 * mul(Jr) + lim(100 * turn(rot(d->xmat + 9 * b), feetR[k]), 20), 8 * soft + .5); }
			else if (plant[k]) { addTask(reduce(Jp, 3), -20 * mul(Jp) + lim(100 * (feetP[k] - p), 20), 300); addTask(reduce(Jr, 3), -20 * mul(Jr) + lim(100 * turn(rot(d->xmat + 9 * b), feetR[k]), 20), 30); }
			else if (run) { double ks = stride.swingStiff; addTask(reduce(Jp, 3), aa[k] + lim(ks * (ar[k] - p) + 1.8 * sqrt(ks) * (av[k] - mul(Jp)), stride.footPush) - swinging(m, d, b, d->xpos + 3 * b), stride.swingPull); addTask(reduce(Jr, 3), -26 * mul(Jr) + lim(180 * turn(rot(d->xmat + 9 * b), feetR[k]), 90), stride.footTurn * (since[k] > .45 * (stride.stance + 2 * stride.flight) ? stride.footFlat : 1)); }
			else { double ks = now().swingStiff; addTask(reduce(Jp, 3), sa + lim(ks * (sr - p) + 1.8 * sqrt(ks) * (sv - mul(Jp)), hurried ? max(250., now().footPush) : now().footPush), now().swingPull); addTask(reduce(Jr, 3), -26 * mul(Jr) + lim(180 * turn(rot(d->xmat + 9 * b), feetR[k]), 60), 10); }
		}
		V3 tgt(support[0], support[1], mode == STAND && tall > 0 ? tall : com0[2] - drop); comerr = com - tgt; if (mode != STAND) comerr.head<2>().setZero(); worst = max(worst, comerr.head<2>().norm());
		double kh = mode == STAND ? 40 : now().heightHold; V3 acc(0, 0, mode == STAND ? clamp(kh * (tgt[2] - com[2]) - 12 * vc[2], -5., 8.) : clamp(kh * (tgt[2] - com[2]) - riseDamp * sqrt(kh) * vc[2], -5., riseMost));
		if (mode == STAND && !moved) for (int k = 0; k < 2; k++) { double cp = com[k] + vc[k] / sqrt(w2), cop = clamp(cp + kcp * (cp - tgt[k]), lo[k] + edge, hi[k] - edge); acc[k] = w2 * (com[k] - cop); }
		else if (hands) acc.head<2>() = (bearPull * (tgt.head<2>() - com.head<2>()) - bearDamp * vc.head<2>()).cwiseMax(-6).cwiseMin(6);
		else acc.head<2>() = w2 * (com.head<2>() - copWant);
		if (run) { if (mode != FLY) { V3 acc_ = runAcc - swingingWeight(m, d); addTask(Jcom.topRows(2), acc_.head<2>(), stride.balance); addTask(Jcom.bottomRows(1), acc_.tail<1>(), stride.height); } } else if (mode == STAND) addTask(Jcom, acc, 60); else { int on = mode == SWING ? 1 - sw : sw; double s = mode == SHIFT ? 0 : now().straight[on]; addTask(Jcom.topRows(2), acc.head<2>(), now().balance); addTask(Jcom.bottomRows(1), acc.tail<1>(), now().balance * now().level * (1 - .98 * s)); } // on a locked leg the body rides over it like a pole: its height is not a choice
		M3 upright = turnR * Eigen::AngleAxisd(thrown[2], V3::UnitZ()).toRotationMatrix() * Eigen::AngleAxisd((mode == STAND ? pitch : run ? stride.lean + runLeaning + tilt : now().lean + tilt + bent) + thrown[1], V3::UnitX()).toRotationMatrix() * Eigen::AngleAxisd((mode == SWING ? (sw ? -1. : 1.) * now().hipDrop : 0.) + swayed + tipped + thrown[0], V3::UnitY())      /* thrown: how a shambling walk throws the chest about, sideways, forwards and round */.toRotationMatrix() * torso0;
		if (reel.norm() > 1e-3) upright = Eigen::AngleAxisd(reel.norm(), reel.normalized()).toRotationMatrix() * upright; reel *= exp(-dt / .3);
		if (hands) { for (int s = 0; s < nHands(); s++) if (handFree[s] || d->xpos[3 * bHandB[s] + 2] < .12) { mj_jacBody(m, d, Jp.data(), nullptr, bHandB[s]); V3 p = Map<V3>(d->xpos + 3 * bHandB[s]); addTask(reduce(Jp, 3), -14 * mul(Jp) + lim(50 * (handP[s] - p), 15), 40 * handHold); } }
		mj_jacBody(m, d, nullptr, Jr.data(), bTorso); addTask(reduce(Jr, 3), 40 * turn(rot(d->xmat + 9 * bTorso), upright) - 12 * mul(Jr) - (run ? swinging(m, d, bTorso, d->xpos + 3 * bTorso, true) : V3(0, 0, 0)), mode == STAND ? (hands ? 1.5 + 6.5 * (1 - handHold) : 8) : run ? (mode == FLY ? .1 : 1) * stride.upright : now().upright);
		if (mode != STAND) { mj_jacBody(m, d, nullptr, Jr.data(), bPelvis); addTask(reduce(Jr, 3), now().pelvisStiff * turn(rot(d->xmat + 9 * bPelvis), turnR * Eigen::AngleAxisd(((run ? stride.lean : now().lean) + tilt + bent) * .6, V3::UnitX()).toRotationMatrix() * Eigen::AngleAxisd(mode == SWING ? (sw ? -1. : 1.) * now().hipDrop : 0., V3::UnitY()).toRotationMatrix() * pelvis0) - 1.9 * sqrt(now().pelvisStiff) * mul(Jr) - (run ? swinging(m, d, bPelvis, d->xpos + 3 * bPelvis, true) : V3(0, 0, 0)), run ? (mode == FLY ? .1 : 1) * stride.pelvisHold : now().pelvisHold); }
		if (run) {   // legs flung past each other twist the body: arms and chest swing the other way and cancel it, as in anyone who runs
			vector<double> Am(3 * nv); mj_angmomMat(m, d, Am.data(), 0); V3 L = mul(Am); MatrixXd K = reduce(Am, 3); addTask(K.row(2), Eigen::Matrix<double, 1, 1>(-stride.untwistRate * L[2]), stride.untwist); addTask(K.topRows(2), -stride.untwistRate * .5 * L.head<2>(), stride.unroll); }
		if (legJ.empty()) for (int k = 0; k < n; k++) { string s = nameOf(m, mjOBJ_JOINT, ind[k]); legJ.push_back(s.rfind("hip_", 0) == 0 || s.rfind("knee", 0) == 0 || s.rfind("ankle", 0) == 0 || s.rfind("subtalar", 0) == 0); }
		if (knee[0] < 0) { knee[0] = jointIndex("knee_angle_r"); knee[1] = jointIndex("knee_angle_l"); }
		int leg = mode == SWING ? 1 - sw : mode == DOUBLE ? sw : -1; { double s = leg < 0 ? 0 : 1; const Gait &g = now(); swayed += (s * (leg ? 1. : -1.) * (leg < 0 ? 0 : g.sway[leg]) - swayed) * .07; bent += (s * (leg < 0 ? 0 : g.bend[leg]) - bent) * .07; }   // leg: the one taking the weight
		if (mode != STAND || !moved || tall > 0) stance.resize(0);                      // standing with its feet anywhere: the legs keep the shape they have, not the tidy one
		const bool copying = run && ref.size() && stride.copyLegs + stride.copyArms + stride.copyTrunk > 0; VectorXd cq, cv; if (copying) { double x = refRow(), rate = ref.size() / (2 * (stride.stance + stride.flight)), big = clamp(.35 + .65 * pace / refSpeed, .4, 1.); cq = refMean + big * (refAt(x) - refMean); cv = big * (refAt(x + .5) - refAt(x - .5)) * rate; }
		for (int k = 0; k < n; k++) { double f = (isRoot[k] ? 0 : mode != STAND && legJ[k] ? (run ? stride.legHold : now().legHold) : moved && legJ[k] ? (tall > 0 ? riseHold : standHold) : 1) * hold[k], q_ = qt[k]; if (mode == STAND && moved && legJ[k] && tall <= 0) { if (stance.size() != n) stance = qi; stance[k] += stanceRate * (qi[k] - stance[k]); q_ = stance[k]; }
			if (mode != STAND) for (int z = 0; z < 2; z++) if (k == knee[z] && now().straight[z] > 0 && (leg == z || (mode == SWING && sw == z))) { double s = now().straight[z]; f = f * (1 - s) + 60 * s; q_ = q_ * (1 - s) - .04 * s; }   // a knee locked straight can carry weight without its thigh muscles
			if (run) for (int z = 0; z < 2; z++) if (k == knee[z]) {               // the leg coming through folds, or its foot drags; it opens again to land on a soft knee
				const RunGait &g = stride; double s = clamp(since[z] / (g.stance + 2 * g.flight), 0., 1.), u = s < .4 ? s / .4 : (1 - s) / .6; u = u * u * (3 - 2 * u); if (!plant[z]) { f = g.foldHold * (.3 + .7 * min(1., 4 * min(s + .05, 1.))); q_ = g.landKnee + (g.fold - g.landKnee) * u; } else { q_ = max(q_, g.landKnee); f = max(f, .1 * g.foldHold); } }
			if (run && !legJ[k] && !isRoot[k] && k > 8) f *= stride.armHold;
			if (!run && vigour.size() == n && !legJ[k] && !isRoot[k]) f *= vigour[k];              // a dead arm hangs: asking it to be anywhere only throws the rest of the body about
			if (copying && !isRoot[k]) { const string nm = mj_id2name(m, mjOBJ_JOINT, ind[k]); double c = legJ[k] ? stride.copyLegs : nm.rfind("elv", 0) == 0 || nm.rfind("shoulder", 0) == 0 || nm.rfind("elbow", 0) == 0 ? stride.copyArms : nm == "flex_extension" || nm == "lat_bending" || nm == "axial_rotation" ? stride.copyTrunk : 0; if (c > 0) { double ks = stride.copyStiff; H(k, k) += c; rhs[k] += c * clamp(ks * (cq[k] - qi[k]) + 1.6 * sqrt(ks) * (cv[k] - vi[k]), -400., 400.); if (!legJ[k]) f *= .2; } }
			H(k, k) += f + 9e-4; rhs[k] += f * (60 * (q_ - qi[k]) - 13 * vi[k]); }
		}
		if (extra) extra->tasks(*this);
		vector<double> M(nv * nv); mj_fullM(m, d, M.data()); Mr.setZero(); for (int i = 0; i < nv; i++) if (col[i] >= 0 && gv[i]) for (int j = 0; j < nv; j++) if (col[j] >= 0) Mr(col[i], col[j]) += gv[i] * M[i * nv + j] * gv[j];
		if (limpArm > 0 && !track.on && vigour.size() == n && legJ.size() == (size_t)n) {              // a joint with nothing left to move it swings as its weight and the rest of the body make it: plan with that, or the body is thrown about by an arm that isn't where the plan has it
			VectorXd bias = VectorXd::Zero(n); bool any = false; for (int k = 0; k < n; k++) any |= !legJ[k] && !isRoot[k] && vigour[k] < .95; if (any) { for (int j = 0; j < nv; j++) if (col[j] >= 0) bias[col[j]] += gv[j] * (d->qfrc_bias[j] - d->qfrc_passive[j]); for (int k = 0; k < n; k++) if (!legJ[k] && !isRoot[k] && vigour[k] < .95) { double M = Mr(k, k); addTask(Mr.row(k) / M, Eigen::Matrix<double, 1, 1>(clamp(-bias[k] / M, -200., 200.)), limpArm * (1 - vigour[k])); } }
		}
		// What the muscles would give at another speed: the same pose, so only the parts of the step that depend on speed are done, and then put back
		vector<double> v0(d->qvel, d->qvel + nv), act0(d->act, d->act + m->na); mju_zero(d->qvel, nv); for (int j = 0; j < nv; j++) if (col[j] >= 0) { if (run) d->qvel[j] = stride.quick * v0[j]; else if (wish[col[j]]) d->qvel[j] = gv[j] * wish[col[j]]; }   // muscles pull less when shortening: judge an arm at the speed it should be moving
		mju_zero(d->act, m->na); mj_fwdVelocity(m, d); mj_fwdActuation(m, d); VectorXd f0 = Map<VectorXd>(d->actuator_force, nu); mju_fill(d->act, 1, m->na); mj_fwdActuation(m, d); mju_copy(x->actuator_force, d->actuator_force, nu); mju_copy(x->qfrc_bias, d->qfrc_bias, nv); mju_copy(x->qfrc_passive, d->qfrc_passive, nv);
		mju_copy(d->qvel, v0.data(), nv); mju_copy(d->act, act0.data(), m->na); mj_fwdVelocity(m, d);
		vector<Col> Fl;
		vector<int> on; for (int g : foot) if (m->geom_type[g] == mjGEOM_CAPSULE && plant[footSide(g)]) on.push_back(g); if (hands) for (int s = 0; s < 4; s++) if (!handFree[s]) for (int g : handG[s]) on.push_back(g); if (track.on) { on.clear(); for (auto &q_ : track.points) if (on.empty() || on.back() != q_.first) on.push_back(q_.first); }
		for (int g : on) for (int s = -1; s < 2; s += 2) {
			if (track.on && find(track.points.begin(), track.points.end(), make_pair(g, s)) == track.points.end()) continue;
			double p[3]; for (int k = 0; k < 3; k++) p[k] = d->geom_xpos[3 * g + k] + s * d->geom_xmat[9 * g + 3 * k + 2] * m->geom_size[3 * g + 1]; p[2] -= m->geom_size[3 * g]; if (p[2] > .03) continue;
			mj_jac(m, d, Jp.data(), nullptr, p, m->geom_bodyid[g]); MatrixXd K = reduce(Jp, 3); double e = mu * .7, E[4][2] = {{e, 0}, {-e, 0}, {0, e}, {0, -e}};
			for (auto &t : E) { Col c; c.k = 0; for (int k = 0; k < n; k++) { double v = 100 * (K(0, k) * t[0] + K(1, k) * t[1] + K(2, k)); if (v && c.k < 64) { c.idx[c.k] = k; c.v[c.k++] = v; } } Fl.push_back(c); }
		}
		bool one = whole && (run || track.on || now().whole > .5) && (mode != STAND || moved || track.on); VectorXd qdd; if (one) qdd = VectorXd::Zero(n); else if (mode == STAND && !moved) qdd = H.llt().solve(rhs); else { VectorXd bias = VectorXd::Zero(n); for (int j = 0; j < nv; j++) if (col[j] >= 0) bias[col[j]] += gv[j] * (d->qfrc_bias[j] - d->qfrc_passive[j]); qdd = grounded(bias, Fl); }
		// what the joints need, and what each muscle could give, both judged at zero speed so natural damping stays in the loop
		VectorXd Dr = VectorXd::Zero(n), need = Mr * qdd; for (int j = 0; j < nv; j++) if (col[j] >= 0) { Dr[col[j]] += gv[j] * gv[j] * m->dof_damping[j]; need[col[j]] += gv[j] * (x->qfrc_bias[j] - x->qfrc_passive[j]); }
		C.resize(nu);
		for (int i = 0; i < nu; i++) {
			Col &c = C[i]; c.k = 0; double g = x->actuator_force[i] - f0[i]; int ad = d->moment_rowadr[i];
			for (int r = 0; r < d->moment_rownnz[i]; r++) {
				int j = d->moment_colind[ad + r], q = col[j]; double v = d->actuator_moment[ad + r] * gv[j]; if (q < 0 || !v) continue;
				int p = 0; while (p < c.k && c.idx[p] != q) p++; if (p == c.k) { if (c.k == 64) continue; c.idx[c.k] = q; c.v[c.k++] = 0; } c.v[p] += v;
			}
			for (int p = 0; p < c.k; p++) { need[c.idx[p]] -= c.v[p] * f0[i]; if (seized[i] > 0) need[c.idx[p]] -= c.v[p] * g; c.v[p] *= seized[i] > 0 ? 0 : g; }
		}
		{ VectorXd has = VectorXd::Zero(n), had = VectorXd::Constant(n, 1e-6); for (int i = 0; i < nu; i++) { double h_ = seized[i] > 0 ? 0 : health[i]; for (int p = 0; p < C[i].k; p++) { double t_ = fabs(C[i].v[p]); had[C[i].idx[p]] += t_; has[C[i].idx[p]] += t_ * h_; } } if (vigour.size() != n) vigour = VectorXd::Ones(n); for (int k = 0; k < n; k++) vigour[k] += .1 * (min(1., has[k] / had[k] / .2) - vigour[k]); }
		for (int z = 0; z < 2; z++) { /* how much is left of what straightens each knee, or of what bends it, whichever is less */ double whole[2] = {1e-6, 1e-6}, left[2] = {0, 0}; for (int i = 0; i < nu; i++) for (int p = 0; p < C[i].k; p++) if (C[i].idx[p] == knee[z]) { const int w_ = C[i].v[p] > 0; whole[w_] += fabs(C[i].v[p]); left[w_] += fabs(C[i].v[p]) * (seized[i] > 0 ? 0 : health[i]); } kneeHas[z] = min(left[0] / whole[0], left[1] / whole[1]); }
		if (!one) for (int k = 0; k < n; k++) if (!isRoot[k]) need[k] += .05 * Dr[k] * 60 * (qt[k] - qi[k]);
		for (Col &f : Fl) C.push_back(f);
		if (mode != STAND || track.on) for (int k = 0; k < n; k++) if (m->jnt_limited[ind[k]] && !isRoot[k]) { double lo_ = m->jnt_range[2 * ind[k]], hi_ = m->jnt_range[2 * ind[k] + 1]; int s = qi[k] < lo_ + .035 ? 1 : qi[k] > hi_ - .035 ? -1 : 0; if (s) { Col c; c.k = 1; c.idx[0] = k; c.v[0] = s * 10; C.push_back(c); } } // a joint against its stop is held by bone and ligament for free: how a locked knee carries weight
		if (track.on && track.learn > 0) {                                     // what the plan got wrong a moment ago (fingers on the floor, soft tissue, friction) is made up for
			Track &t = track; if (t.lack.size() != n) t.lack = VectorXd::Zero(n); if (t.was.size() == n && jointAcc.size() == n) { VectorXd got(n); for (int k = 0; k < n; k++) got[k] = (vi[k] - t.was[k]) / dt - jointAcc[k]; for (int k = 0; k < n; k++) got[k] = clamp(got[k], -60., 60.); t.lack += min(1., dt * t.learn) * (Mr * got) - .3 * dt * t.lack; for (int k = 0; k < n; k++) { double top = isRoot[k] ? (k < 3 ? 80 : 40) : Mr(k, k) * 20 + 1; t.lack[k] = clamp(t.lack[k], -top, top); } }
			t.was = vi; need -= t.lack; }
		if (one) { solveWhole(need, x->qfrc_bias); for (int i = 0; i < nu; i++) if (seized[i] > 0) a[i] = 1; } else {
		VectorXd w(n); for (int k = 0; k < n; k++) w[k] = isRoot[k] ? .6 * guard : (vigour.size() == n && legJ.size() == (size_t)n && !legJ[k] ? .05 + .95 * vigour[k] : 1.) / sqrt(Mr(k, k) * 20 + .4 * Dr[k] + 1e-3);
		for (Col &c : C) for (int p = 0; p < c.k; p++) c.v[p] *= w[c.idx[p]];
		int N = C.size(); VectorXd prev = VectorXd::Zero(N), ub = VectorXd::Constant(N, 30.), out; for (int i = 0; i < nu; i++) { prev[i] = d->act[i]; ub[i] = seized[i] > 0 ? 0 : health[i] * (1 - stun[i]); }
		solve(need.cwiseProduct(w), prev, ub, nu, out); resid = need; asked = need; jointAcc = qdd; for (int i = 0; i < N; i++) for (int p = 0; p < C[i].k; p++) resid[C[i].idx[p]] -= C[i].v[p] * out[i] / w[C[i].idx[p]]; floorN = 100 * out.segment(nu, Fl.size()).sum(); a = out.head(nu); for (int i = 0; i < nu; i++) if (seized[i] > 0) a[i] = 1; }
		for (int i = 0; i < nu; i++) { if (tremor > 0) { shaky = (shaky * 1103515245u + 12345u) & 0x7fffffffu; noise[i] += .12 * (tremor * (2. * shaky / 0x7fffffff - 1) * 2.4 - noise[i]); a[i] = clamp(a[i] * (1 + 3 * noise[i]), 0., 1.); } double tau = a[i] > d->act[i] ? .015 : .05; d->ctrl[i] = clamp(d->act[i] + (a[i] - d->act[i]) * max(tau / dt, 1.), 0., 1.); }
	}
	drive();
}
void MuscleBody::step() {
	mju_zero(d->qfrc_applied, nv);
	for (size_t p = 0; p < pushes.size();) { Push &q = pushes[p]; double t[3] = {0, 0, 0}, at[3]; mju_mulMatVec3(at, d->xmat + 9 * q.body, q.at.data()); mju_addTo3(at, d->xpos + 3 * q.body); mj_applyFT(m, d, q.f.data(), t, at, q.body, d->qfrc_applied); if ((q.left -= m->opt.timestep) <= 1e-9) pushes.erase(pushes.begin() + p); else p++; }
	touch.push(m, d); if (begun) mj_step2(m, d); else mj_step(m, d); begun = false;
}
void MuscleBody::drive() { if (!begun) grip(false); stun *= exp(-dt / .22); for (int k = 0; k < sub; k++) step(); }
// least effort: min |Aa-b|^2 + e|a|^2 + s|a-prev|^2, 0<=a<=ub, by Newton's method on the small (joint-sized) dual problem
// Only the muscles that come on or go off between rounds change the matrix, so it is carried along instead of being built again each time.
void MuscleBody::solve(const VectorXd &b, const VectorXd &prev, const VectorXd &ub, int nm, VectorXd &out) {
	int N = C.size(); ArrayXd e(N), v(N), u(N), w(N); if (y.size() != n) y = VectorXd::Zero(n); MatrixXd K = MatrixXd::Identity(n, n); double tol = 1e-6 * (1 + b.cwiseAbs().maxCoeff()); out.resize(N); vector<char> in(N, 0);
	auto At = [&](const VectorXd &z, ArrayXd &r) { const double *zz = z.data(); for (int i = 0; i < N; i++) { double s = 0; const Col &c = C[i]; for (int p = 0; p < c.k; p++) s += c.v[p] * zz[c.idx[p]]; r[i] = s; } };
	e.head(nm).setConstant(effort + smooth); e.tail(N - nm).setConstant(4e-3); const ArrayXd hi = ub.array(), ie = e.inverse();
	At(y, v); v *= ie; v.head(nm) += smooth * prev.head(nm).array() * ie.head(nm); LLT<MatrixXd> L(n); double *k_ = K.data();
	for (iters = 0; iters < 80; iters++) {
		VectorXd g = y - b; w = v.max(0.).min(hi); bool changed = iters == 0;
		for (int i = 0; i < N; i++) {
			const Col &c = C[i]; if (w[i] != 0) for (int p = 0; p < c.k; p++) g[c.idx[p]] += c.v[p] * w[i];
			char now_in = v[i] > 0 && v[i] < hi[i]; if (now_in == in[i]) continue; in[i] = now_in; changed = true; const double f = now_in ? ie[i] : -ie[i];
			for (int p = 0; p < c.k; p++) { const double s = c.v[p] * f; const int r = c.idx[p]; for (int q = 0; q < c.k; q++) { const int z = c.idx[q]; if (z <= r) k_[z * n + r] += s * c.v[q]; } }
		}
		if (g.cwiseAbs().maxCoeff() < tol) break;
		if (changed) L.compute(K.selfadjointView<Lower>()); VectorXd dy = -L.solve(g); At(dy, u); double c0 = dy.dot(y - b), c1 = dy.squaredNorm(); const ArrayXd ue = u * ie;
		auto slope = [&](double t) { return c0 + t * c1 + (u * (v + t * ue).max(0.).min(hi)).sum(); };
		double t = 1; if (slope(1) > 0) { double l = 0, h = 1; for (int k = 0; k < 40; k++) { t = .5 * (l + h); if (slope(t) < 0) l = t; else h = t; } t = .5 * (l + h); }
		y += t * dy; v += t * ue;
	}
	out = v.max(0.).min(hi).matrix();
}

// ---- stepping: where the body is headed (its capture point) grows away from the foot it stands on, so each foot goes where it will be caught
typedef Vector2d V2;
static V2 fwdOf(double a) { return V2(sin(a), -cos(a)); }                   // heading 0 faces -y
static V2 sideOf(double a, int k) { return (k ? 1. : -1.) * V2(cos(a), sin(a)); } // towards foot k: right (0) is -x
static V2 spin(double a, const V2 &v) { return V2(cos(a) * v[0] - sin(a) * v[1], sin(a) * v[0] + cos(a) * v[1]); }
static double wrap(double a) { while (a > M_PI) a -= 2 * M_PI; while (a < -M_PI) a += 2 * M_PI; return a; }
int MuscleBody::footSide(int g) const { string s = nameOf(m, mjOBJ_GEOM, g); return s[s.size() - 1] == 'l'; }
V2 MuscleBody::where() const { return V2(d->subtree_com[0], d->subtree_com[1]); }
const char *MuscleBody::phase() const { static const char *n[] = {"stand", "shift", "swing", "double", "fly"}; return n[mode]; }
void MuscleBody::walkTo(double x_, double y_, double v, double r) { goal = V2(x_, y_); speed = v > 0 ? v : v < 0 ? -v * gait.speed : gait.speed; arrive = r;      // below zero: that many times its usual speed
	 onSpot = false; if (gathering && r > 0 && (goal - V2(d->subtree_com[0], d->subtree_com[1])).norm() < r + 1) return; going = true; }      // still collecting itself after a run: feet under it first, then the rest of the way
void MuscleBody::turnTo(double x_, double y_) { walkTo(x_, y_, 0, 0); onSpot = true; }
void MuscleBody::stop() { going = false; }
static double yawOf(const M3 &R, const M3 &R0) { M3 Q = R * R0.transpose(); return atan2(Q(1, 0) - Q(0, 1), Q(0, 0) + Q(1, 1)); }
V2 MuscleBody::centre(int k) const { return feetP[k].head<2>() + spin(yawOf(feetR[k], flatR[k]), offC[k]); }
void MuscleBody::corners(int k, vector<V2> &p, double mg) const { double a = yawOf(feetR[k], flatR[k]); V2 c0 = centre(k), l = boxLo[k] + V2(mg, mg + .01), h = boxHi[k] - V2(mg, mg + .01 + (mode == STAND ? 0. : now().noHeel[k])); for (V2 q : {V2(l[0], l[1]), V2(h[0], l[1]), V2(h[0], h[1]), V2(l[0], h[1])}) p.push_back(c0 + spin(a, q)); }
static vector<V2> hull(vector<V2> p) { sort(p.begin(), p.end(), [](const V2 &a, const V2 &b) { return a[0] < b[0] || (a[0] == b[0] && a[1] < b[1]); }); vector<V2> h; auto cr = [](V2 a, V2 b, V2 c) { return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]); }; for (int s = 0; s < 2; s++) { size_t t = h.size(); for (auto &q : p) { while (h.size() >= t + 2 && cr(h[h.size() - 2], h.back(), q) <= 0) h.pop_back(); h.push_back(q); } h.pop_back(); reverse(p.begin(), p.end()); } return h; }
static V2 clip(const vector<V2> &h, const V2 &p, double *out = nullptr) {       // nearest point inside; out: how far outside it was
	bool in = true; double best = 1e9; V2 q = p; int N = h.size(); for (int i = 0; i < N; i++) { V2 a = h[i], e = h[(i + 1) % N] - a; if (e[0] * (p[1] - a[1]) - e[1] * (p[0] - a[0]) < 0) in = false; double t = clamp((p - a).dot(e) / max(1e-12, e.squaredNorm()), 0., 1.); V2 r = a + t * e; double l = (p - r).norm(); if (l < best) { best = l; q = r; } }
	if (out) *out = in ? -best : best; return in ? p : q;
}
static Vector2d clipHull(const vector<V2> &pts, const V2 &p) { return clip(hull(pts), p); }
double MuscleBody::footLoad(int k) const { double f = 0, w[6]; for (int i = 0; i < d->ncon; i++) for (int j = 0; j < 2; j++) { int g = d->contact[i].geom[j]; if (g >= 0 && isFoot(nameOf(m, mjOBJ_GEOM, g)) && footSide(g) == k) { mj_contactForce(m, d, i, w); f += w[0]; } } return f; }
// On the floor, after a recorded movement: the pose, the tilt of hips and chest, and the weight kept inside whatever it leans on.
void MuscleBody::trackTasks(const V3 &com, const V3 &vc, const MatrixXd &Jcom) {
	if (bodyGeoms.empty()) for (int g = 0; g < m->ngeom; g++) if (m->geom_type[g] == mjGEOM_CAPSULE && (m->geom_contype[g] || m->geom_conaffinity[g]) && m->geom_bodyid[g] != bHead) { string s = nameOf(m, mjOBJ_GEOM, g); if (s.find("dist") == string::npos && s.find("mid") == string::npos && s.find("thumb") == string::npos && s.find("1mc") == string::npos) bodyGeoms.push_back(g); }
	Track &t = track; clock += dt; vector<double> Jp(3 * nv), Jr(3 * nv); auto mul = [&](const vector<double> &K) { V3 r = V3::Zero(); for (int i = 0; i < 3; i++) for (int j = 0; j < nv; j++) r[i] += K[i * nv + j] * d->qvel[j]; return r; };
	double e2 = 0; int ne = 0; for (int k = 0; k < n; k++) { double q_ = d->qpos[ind[k]], v_ = d->qvel[ind[k]], w = isRoot[k] ? 0 : t.joints * hold[k]; double a_ = clamp(t.stiff * (t.q[k] - q_) + t.damp * (t.v[k] - v_), -120., 120.); H(k, k) += w + 9e-4; rhs[k] += w * a_; if (k >= n - 14 && k % 7 != 6) { double e = t.q[k] - q_; e2 += e * e; ne++; } }
	// a joint near its end stop: there is nothing to be had by pushing on
	if (stops.empty()) { stops.assign(n, V2(-1e9, 1e9)); for (int j = 0; j < m->njnt; j++) if (m->jnt_limited[j] && j < (int)m->njnt) { int k = col[m->jnt_dofadr[j]]; if (k >= 0 && !isRoot[k] && dep[j] < 0) stops[k] = V2(m->jnt_range[2 * j], m->jnt_range[2 * j + 1]); } }
	for (int k = 0; k < n; k++) { double q_ = d->qpos[ind[k]], v_ = d->qvel[ind[k]], m_ = .10, over = q_ + .08 * v_ - (stops[k][1] - m_), under = stops[k][0] + m_ - q_ - .08 * v_, x = max(over, under); if (x <= 0 || stops[k][1] - stops[k][0] < .5) continue; double w = t.stops * min(1., x / .08), a_ = (over > under ? -1 : 1) * 150 * x - 20 * v_; H(k, k) += w; rhs[k] += w * clamp(a_, -120., 120.); }
	auto tilt_ = [&](int b, const M3 &want, double w) { mj_jacBody(m, d, nullptr, Jr.data(), b); V3 r = turn(rot(d->xmat + 9 * b), want); addTask(reduce(Jr, 3), 60 * r - 14 * mul(Jr), w); return r.norm(); };
	double tp = tilt_(bPelvis, t.pelvis, t.trunk), tt = tilt_(bTorso, t.torso, t.trunk); t.error = sqrt(e2 / max(1, ne)) + .5 * (tp + tt);
	// what it is leaning on
	vector<V2> P; t.touching = 0; t.points.clear(); map<int, int> seen; for (int g : bodyGeoms) for (int s = -1; s < 2; s += 2) {
		double p[3]; for (int k = 0; k < 3; k++) p[k] = d->geom_xpos[3 * g + k] + s * d->geom_xmat[9 * g + 3 * k + 2] * m->geom_size[3 * g + 1]; p[2] -= m->geom_size[3 * g]; if (p[2] > .012) continue;
		int b = m->geom_bodyid[g]; bool go = b < (int)t.leave.size() && t.leave[b]; t.touching++; if (go) continue; P.push_back(V2(p[0], p[1])); t.points.push_back({g, s}); int id = 2 * g + (s > 0); seen[id]++;
		// the floor only pushes on what stays put on it: a point it counts on must not be planned to lift or slide
		V3 at(p[0], p[1], p[2]); auto f = t.anchor.find(id); if (f == t.anchor.end() || (f->second - at).head<2>().norm() > .06) f = t.anchor.insert_or_assign(id, at).first; mj_jac(m, d, Jp.data(), nullptr, p, b); MatrixXd K = reduce(Jp, 3); V3 pull = 60 * (f->second - at); pull[2] = 0; addTask(K, pull - 25 * mul(Jp), t.stick); }
	for (auto i = t.anchor.begin(); i != t.anchor.end();) i = seen.count(i->first) ? next(i) : t.anchor.erase(i);                                              // it stays where it leans
	if (t.foot >= 0) { int b = t.foot < 2 ? bCal[t.foot] : bHandB[t.foot - 2]; mj_jacBody(m, d, Jp.data(), Jr.data(), b); V3 e = 160 * (t.footAt - V3(Map<V3>(d->xpos + 3 * b))) + 22 * (t.footVel - mul(Jp)); double l = e.norm(); if (l > 60) e *= 60 / l; addTask(reduce(Jp, 3), e, t.footPull); }      // the foot that comes through is put down where it is needed
	addTask(Jcom.bottomRows(1), Eigen::Matrix<double, 1, 1>(clamp(40 * (t.height - com[2]) - 11 * vc[2], -5., 7.)), t.up);
	if (P.size() >= 3) { double w2 = 9.81 / max(.25, com[2]), w = sqrt(w2); V2 xi = com.head<2>() + vc.head<2>() / w, c = V2::Zero(); for (auto &p : P) c += p / P.size(); support = V3(t.target[0], t.target[1], 0); auto h = hull(P); vector<V2> in; for (auto &p : h) { V2 r = p - c; double l = r.norm(); in.push_back(c + r * max(.1, 1 - t.edge / max(l, .02))); }
		copWant = clipHull(in, xi + kcp * (xi - V2(support[0], support[1]))); addTask(Jcom.topRows(2), w2 * (com.head<2>() - copWant), t.across); }
}
// Running. One leg at a time is a spring: the weight comes down on it, and it throws it up and on again. What keeps it upright is where each foot is put.
// A recorded stride to go by: a row for each moment from one landing of the left foot to the next.
bool MuscleBody::learnRun(const char *file) {
	FILE *f = fopen(file, "r"); if (!f) return false; int rows = 0; double secs = 0; if (fscanf(f, "rows %d seconds %lf speed %lf", &rows, &secs, &refSpeed) != 3) { fclose(f); return false; }
	std::vector<Vec> r(rows, Vec(n)); double h; for (auto &q : r) { for (int k = 0; k < n; k++) if (fscanf(f, "%lf", &q[k]) != 1) { fclose(f); return false; } if (fscanf(f, "%lf", &h) != 1) { fclose(f); return false; } }
	fclose(f); refMean = Vec::Zero(n); for (auto &q : r) refMean += q / rows; ref = r; return true;
}
double MuscleBody::refRow() const {                                          // where in it he is, judged by his own feet: his step may be quicker or slower than theirs
	const double half = ref.size() / 2., down = 13; int st = 1 - sw; double x = mode == FLY ? stride.copyLand + down + (half - down) * std::min(1., clock / std::max(.02, stride.flight)) : stride.copyLand + down * std::min(1., clock / stride.stance); return x + (st == 0 ? half : 0);
}
Eigen::VectorXd MuscleBody::refAt(double x) const { int N = ref.size(); x = fmod(fmod(x, N) + N, N); int i = (int)x; double u = x - i; return (1 - u) * ref[i % N] + u * ref[(i + 1) % N]; }
void MuscleBody::startRun(const V3 &com, const V3 &vc) { run = true; endStop(); slowed = 0; if (canStop) stride = cruising; runLeaning = 0; strides = 0; pace = max(.3, vc.head<2>().dot(fwdOf(heading))); int k = 1 - sw; ar[k] = Map<V3>(d->xpos + 3 * bCal[k]); av[k].setZero(); aa[k].setZero(); since[k] = 0; plant[k] = false; footAim = centre(sw); touchDown(sw, com, vc); }
void MuscleBody::touchDown(int k, const V3 &com, const V3 &vc) {              // foot k takes the weight; the other is on its way through
	plant[k] = true; sw = 1 - k; V3 p = Map<V3>(d->xpos + 3 * bCal[k]); feetP[k] = V3(p[0], p[1], flatZ); double a = yawOf(rot(d->xmat + 9 * bCal[k]), flatR[k]); feetR[k] = Eigen::AngleAxisd(a, V3::UnitZ()).toRotationMatrix() * flatR[k]; mode = SWING; clock = 0; runZ = com[2]; strides++; steps++;
	V2 to = goal - com.head<2>(); double e = going ? wrap(atan2(to[0], -to[1]) - heading) : 0; aimYaw = heading + clamp(e, -stride.turn, stride.turn); if (run) aimYaw -= beyond(offLine(aimYaw));      // twisted by a knock: run the way the hips face, and come back a little each stride
}
void MuscleBody::planRun(const V3 &com, const V3 &vc) {
	V2 v = vc.head<2>(); double D = (goal - com.head<2>()).norm(); if (going && D < arrive) going = false;
	if (canStop && !(charging && !stopping)) {      // (one that means to run into you does not stop) time to think about stopping? Once it has begun it goes through with it, unless the place moves well away
		double vf = max(0., v.dot(fwdOf(aimYaw))), room = D - arrive - stopper.early, needs = vf * vf / (2 * stopper.begin); if (!wantRun || !going || room < needs) stopping = true; else if (room > 1.5 * needs + .3) stopping = false;
		slowed = clamp(slowed + (stopping ? dt : -dt) / .12, 0., 1.); for (int i = 0; i < RunGait::N; i++) stride.data()[i] = (1 - slowed) * cruising.data()[i] + slowed * stopper.stride.data()[i]; }
	const bool halting = canStop && stopping; const RunGait &g = stride; const double G = 9.81; double Ts = g.stance, Tf = g.flight, Tsw = Ts + 2 * Tf;
	double want = wantRun && going ? min(g.speed, max(.4, sqrt(2 * runBrake * max(0., D - arrive)) + .3)) : runLeast; if (halting) want = going ? min(want, max(stopper.least, sqrt(2 * stopper.begin * max(0., D - arrive)))) : stopper.least; want *= max(.3, 1 - 3 * reel.norm()); want *= max(.35, 1 - 2 * fabs(beyond(offLine(aimYaw)))); pace += clamp(want - pace, -(halting ? stopper.drop : 2.2) * dt, g.build * dt); pace = min(pace, max(.3, v.dot(fwdOf(aimYaw))) + g.push); heading += clamp(wrap(aimYaw - heading), -.02, .02);
	V2 f = fwdOf(aimYaw), vd = f * pace; int st = 1 - sw; for (int k = 0; k < 2; k++) since[k] += dt;
	// where the next foot goes: under where the weight will be halfway through the stance, further out if it is going too fast
	double left = mode == FLY ? max(.02, Tf - clock) : max(0., Ts - clock) + Tf; V2 sd = sideOf(aimYaw, sw), at = com.head<2>() + v * left; V2 er = v - vd; double va = v.dot(f), vs = v.dot(sd), ea = clamp(va - pace, -g.reachBack, halting ? stopper.fore : .6);
	V2 u = at + f * clamp(va * Ts * .5 * (g.cruise + (g.ahead - g.cruise) * clamp((want - va) / g.ease, 0., 1.)) + g.brake * ea, -.45, .55) + sd * (vs * Ts * .5 * g.side + g.brake * g.side * vs + g.width * .5); { double lat = (u - centre(st)).dot(sd); double lo_ = max(.09, g.width * .7); if (lat < lo_ && mode != FLY) u += sd * (lo_ - lat); if (lat > .55) u += sd * (.55 - lat); }
	if (left > .05) footAim = u; feetR[sw] = Eigen::AngleAxisd(aimYaw, V3::UnitZ()).toRotationMatrix() * flatR[sw];
	auto carry = [&](int k, V2 heel, double T, double r) {                    // bring foot k through, there in r seconds
		double q = max(r, .05); for (int i = 0; i < 2; i++) { if (r > .04) { double D_ = heel[i] - ar[k][i], j = 60 * D_ / (q * q * q) - 36 * av[k][i] / (q * q) - 9 * aa[k][i] / q; aa[k][i] = clamp(aa[k][i] + j * dt, -120., 120.); } else aa[k][i] = -av[k][i] / .05; av[k][i] += aa[k][i] * dt; ar[k][i] += av[k][i] * dt; }
		double s = clamp(1 - r / T, 0., 1.), pk = g.peak, z, dz; if (s < pk) { double y = s / pk; z = y * y * (3 - 2 * y); dz = 6 * y * (1 - y) / (pk * T); } else { double y = (1 - s) / (1 - pk); z = y * y * (3 - 2 * y); dz = -6 * y * (1 - y) / ((1 - pk) * T); } { static thread_local int toe[2] = {-1, -1}; if (toe[0] < 0) { toe[0] = mj_name2id(m, mjOBJ_BODY, "toes_r"); toe[1] = mj_name2id(m, mjOBJ_BODY, "toes_l"); } double hang = d->xpos[3 * bCal[k] + 2] - d->xpos[3 * toe[k] + 2]; z += clamp(hang, 0., .2) * min(1., 6 * (1 - s)) / g.lift; }   // toes that hang down need the heel that much higher
		ar[k][2] = flatZ + g.lift * z; av[k][2] = g.lift * dz; aa[k][2] = 0; };
	carry(sw, footAim - spin(aimYaw, offC[sw]), Tsw, left); if (mode != FLY) { V2 past = ar[sw].head<2>() - centre(st); double l = past.dot(sd), a_ = fabs(past.dot(f)); if (l < .11 && a_ < .25) ar[sw].head<2>() += sd * min(.012, .11 - l); }   // past the other leg, not into it
	if (mode == FLY) {
		// the foot that has just pushed off starts forward: it lands a whole stance and flight after the other
		V2 far = at + v * (Ts + Tf) + f * va * Ts * .5 - sd * g.width * .5; carry(st, far - spin(aimYaw, offC[st]), Tsw, left + Ts + Tf); feetR[st] = Eigen::AngleAxisd(aimYaw, V3::UnitZ()).toRotationMatrix() * flatR[st];
		if (clock > .3 * Tf && (footLoad(sw) > 30 || clock > Tf + .25)) touchDown(sw, com, vc); if (mode == FLY) return; st = 1 - sw; Ts = g.stance;
	}
	double t = min(clock, Ts), k = M_PI / Ts, stand = comZ - g.crouch, z0 = strides < 2 ? com[2] : runZ + (stand - runZ) * min(1., t / Ts), vr = -G * Tf / 2 + G * ((Ts + Tf) * .5 * (1 - cos(k * t)) - t), zr = z0 - G * Tf / 2 * t + G * ((Ts + Tf) * .5 * (t - sin(k * t) / k) - t * t / 2), ff = G * ((1 + Tf / Ts) * M_PI / 2 * sin(k * t) - 1);
	runAcc[2] = clamp(ff + g.spring * (zr - com[2]) + 1.4 * sqrt(g.spring) * (vr - vc[2]), -G, 22.);
	V2 c = centre(st), press = c + fwdOf(yawOf(feetR[st], flatR[st])) * (g.copFrom + (g.copTo - g.copFrom) * t / Ts); vector<V2> box; corners(st, box, .008); V2 xe = v - vd; copWant = clipHull(box, press + xe * g.toe); runAcc.head<2>() = (com.head<2>() - copWant) * (G + runAcc[2]) / max(.5, com[2]);
	runAcc.head<2>() += f * clamp(g.drive * (pace - va), halting ? -stopper.cap : -2., 3.); runLeaning += .06 * (g.leanIn * clamp(pace - va, -.5, 1.5) - runLeaning);
	bool gone = (com.head<2>() - c).dot(f) > .48;
	if (clock >= Ts || gone) {
		slowing = !wantRun || !going || halting ? slowing + 1 : 0; if ((!wantRun || !going || halting) && v.norm() < (halting ? stopper.toWalk : runToWalk) && (fabs(vs) < (halting ? stopper.even : runEven) || slowing > (halting ? 1 : 8))) { run = false; double on_ = halting ? stopper.walkOut : walkOut; if (!going && on_ > .05) { going = true; goal = com.head<2>() + f * on_; arrive = .2; speed = now().speed; }   // out of a run at a walk, not to a dead stop
			 int s_ = sw; sw = st; plant[s_] = false; catching = true; caught = 0; gathering = halting; gathered = 0; if (halting) going = false; V3 r0 = ar[s_], v0 = av[s_]; lift(s_); sr = r0; sv = v0; return; }   // slow enough to walk
		plant[st] = false; ar[st] = Map<V3>(d->xpos + 3 * bCal[st]); av[st].setZero(); aa[st].setZero(); since[st] = 0; mode = FLY; clock = 0;
	}
}
void MuscleBody::lift(int k) { sw = k; hurried = false; plant[k] = false; mode = SWING; clock = 0; swT = now().swing[k]; sr = Map<V3>(d->xpos + 3 * bCal[k]); sv.setZero(); sa.setZero(); steps++; moved = true; }
void MuscleBody::land() { int k = sw; if (gather > 0) gather--; plant[k] = true; V3 p = Map<V3>(d->xpos + 3 * bCal[k]); feetP[k] = V3(p[0], p[1], flatZ); double a = yawOf(rot(d->xmat + 9 * bCal[k]), flatR[k]); feetR[k] = Eigen::AngleAxisd(a, V3::UnitZ()).toRotationMatrix() * flatR[k]; mode = DOUBLE; clock = 0; cop0 = copWant; if (++caught >= rescueSteps || going || gathering) catching = false; if (gathering && ++gathered >= 8) gathering = false; if (canStop && stopping && going && (goal - V2(d->subtree_com[0], d->subtree_com[1])).norm() > arrive + 1.6) endStop(); if (wantRun && going && !catching && !pivot && steps > 2 && !stopping) { vector<double> jt(3 * nv); mj_jacSubtreeCom(m, d, jt.data(), 0); V3 vc = V3::Zero(); for (int i = 0; i < 3; i++) for (int j = 0; j < nv; j++) vc[i] += jt[i * nv + j] * d->qvel[j]; startRun(Map<V3>(d->subtree_com), vc); } }
bool MuscleBody::shouldStep(const V3 &com, const V3 &vc, double w) {
	V2 xi = com.head<2>() + vc.head<2>() / w; vector<V2> p; corners(0, p, rescue.stepEdge); corners(1, p, rescue.stepEdge); auto h = hull(p); double out; clip(h, xi, &out);
	if (moved) { vector<V2> q; corners(0, q, .012); corners(1, q, .012); copWant = clip(hull(q), xi + kcp * (xi - V2(support[0], support[1]))); }
	if (going) { V2 to = goal - com.head<2>(); pivot = fabs(wrap(atan2(to[0], -to[1]) - heading)) > pivotAt; catching = false; mode = SHIFT; clock = 0; V2 s0 = xi - centre(0), s1 = xi - centre(1); sw = s0.dot(fwdOf(heading)) > 0 && s0.norm() > s1.norm() ? 0 : 1; if (s0.norm() < s1.norm()) sw = 1; else sw = 0; plan(com, vc, w); return true; }
	double l0 = footLoad(0), l1 = footLoad(1); bare = min(l0, l1) < 40 && max(l0, l1) > 300 ? bare + 1 : 0;
	if (useBare && bare >= 3) { catching = true; caught = 0; lift(l0 < l1 ? 0 : 1); return true; }      // tipped onto one leg: use the free foot
	if (out < 0) return false;
	const Choice now_ = choose(xi, w); if (now_.foot < 0) return false;
	if (canStop && steady < 1.2) { gathering = true; gathered = 0; }      // one more step just after coming to a stand: still part of stopping
	catching = true; caught = 0; swapped = false; lift(now_.foot); if (!gathering) swT = now_.secs; return true;
}
void MuscleBody::settle(const V3 &com) { if (gathering) steady = 0; mode = STAND; run = false; tilt = 0; catching = false; endStop(); clock = 0; V2 c = .5 * (centre(0) + centre(1)); support = V3(c[0], c[1], 0); going = false; }
static const double USED = 3;      // over how long it gets used to a way of turning over (s)
static const double MISS = .05, QUICK = .2, WAIT = .1, FAST = 2.2;      // walking: a landing spot this far out of reach (m) calls for a quicker step; the quickest (s); what each second of haste costs (m); how fast a foot gets there, once it is off the floor (m/s)
static const double ROLL = .7;      // how much of the body's own turning over counts as falling
static V2 past(const V2 &way);
// ---- catching itself. Every choice is judged by where it will be falling when that choice is finished, against where its feet will be by then: moving has to be worth the time on one leg
static const double SLOWEST = .36, INSIDE = .03, HURRY = .2, WORTH = .02, PRESS = .02, FREE = .06, WIDEST = .7, SWAP = .12, PAST = .1, LUNGE = .8, APART = .25;      // longest swing (s); this far inside its feet is safe enough (m); what haste costs (m per s); how much better a step must be than staying (m); pressure really gets to this far inside the foot (m); time to take the weight off a loaded foot (s); widest step (m); until when it may change its mind about the foot (s); how far past the point it is falling to it puts the foot, to have something in hand (m); staying in a lunge is a poor place to be: what each metre that one foot is further ahead than this costs (m)
static V2 past(const V2 &way) { const double l = way.norm(); return l > .01 ? V2(way * (PAST / l)) : V2(0, 0); }
MuscleBody::Choice MuscleBody::ifStay(const V2 &xi, double w) const {
	vector<V2> p; corners(0, p, PRESS); corners(1, p, PRESS); V2 at = clip(hull(p), xi); p.clear(); corners(0, p, 0); corners(1, p, 0);
	Choice c; c.secs = .3; clip(hull(p), at + (xi - at) * exp(w * c.secs), &c.off); const V2 f = fwdOf(heading), mid = .5 * (centre(0) + centre(1)); c.off = max(c.off, -INSIDE); if ((xi - mid).dot(f) > 0) c.off += LUNGE * max(0., abs((centre(0) - centre(1)).dot(f)) - APART); return c;
}
MuscleBody::Choice MuscleBody::ifStep(int k, const V2 &xi, double w, double gone) const {
	const int s = 1 - k; vector<V2> p, on; corners(s, p, PRESS); corners(s, on, 0); const V2 at = clip(hull(p), xi), c0 = centre(s), f = fwdOf(heading), sd = sideOf(heading, k); const double lk = footLoad(k), ls = footLoad(s), late = gone > 0 ? 0 : FREE * lk / max(1., lk + ls);
	Choice best; best.off = 1e9; double top = 1e9; for (double T = rescue.swing[k]; T < SLOWEST + .01; T += .04) {
		const V2 xe = at + (xi - at) * exp(w * max(.06, T + late - gone)), rel = xe + past(xi - at) - c0, u = c0 + f * clamp(rel.dot(f), -rescue.backStep, max(.5, rescue.maxStep + .1)) + sd * clamp(rel.dot(sd), .1, WIDEST);
		vector<V2> q = on; for (V2 b : {V2(boxLo[k][0], boxLo[k][1]), V2(boxHi[k][0], boxLo[k][1]), V2(boxHi[k][0], boxHi[k][1]), V2(boxLo[k][0], boxHi[k][1])}) q.push_back(u + spin(heading, b));
		double off; clip(hull(q), xe, &off); off = max(off, -INSIDE); const double cost = off + HURRY * (SLOWEST - T); if (cost < top) { top = cost; best.foot = k; best.secs = T; best.off = off; } }
	return best;
}
MuscleBody::Choice MuscleBody::choose(const V2 &xi, double w) const { Choice s = ifStay(xi, w), a = ifStep(0, xi, w), b = ifStep(1, xi, w); if (b.off < a.off) a = b; return a.off < s.off - WORTH ? a : s; }
// Where it is falling to, for the steps of a walk: a chest and arms thrown over to one side stop again, and then that swing carries on as movement of the whole body. Looking at the speed of its weight alone misses it.
// Only what is out of the ordinary counts: a limp that throws it over at every step has wider steps of its own for that
// Not once a knee has lost most of what straightens or bends it: those limps are learned without it, and with it one on a dead thigh arrived 64 times in 200, not 120. A dead shin does better with it, 193 and not 165
bool MuscleBody::sound() const { return min(kneeHas[0], kneeHas[1]) > .5; }
V2 MuscleBody::falling(const V3 &com, const V3 &vc, double w) { mj_subtreeVel(m, d); const double *L = d->subtree_angmom, s = ROLL / (m->body_subtreemass[0] * max(.4, com[2])); V2 now_ = spin(-heading, s * V2(L[1], -L[0])), &used = usedTo[mode == SWING][sw]; const V2 odd = now_ - used; used += odd * min(1., dt / USED); return com.head<2>() + (vc.head<2>() + spin(heading, odd)) / w; }
void MuscleBody::plan(const V3 &com, const V3 &vc, double w) {
	V2 xi = catching || !sound() ? V2(com.head<2>() + vc.head<2>() / w) : falling(com, vc, w); const Gait &g = now(); double drops = g.crouch - (mode == SWING ? g.tall[1 - sw] : mode == DOUBLE ? g.tall[sw] : 0); com0[2] += (comZ - drops - com0[2]) * .06;
	double want = heading; len = 0;
	if (going) { V2 to = goal - com.head<2>(); double D = to.norm(); if (onSpot ? fabs(wrap(atan2(to[0], -to[1]) - heading)) < .12 : D < arrive) going = false; else { want = atan2(to[0], -to[1]); double e = wrap(want - heading); len = min(g.maxStep, speed * (.5 * (g.swing[0] + g.swing[1]) + g.both)) * max(turnLen, cos(e)); if (fabs(e) < .25) pivot = false; if (onSpot || pivot) len = 0; len *= max(0., 1 - 5 * reel.norm()); if (gather > 0) { len = 0; want = heading; } len = min(len, max(.05, D - arrive + .1)); } }
	if (!going && gathering) { V2 to = goal - com.head<2>(); double e = wrap(atan2(to[0], -to[1]) - heading); if (to.norm() > .25 && fabs(e) > .1) want = heading + e; }      // it squares up to you while it gets its feet under it, but not for a few degrees: this close a small step aside changes the direction a lot
	double big = fabs(wrap(want - heading)), most = big > turnFrom ? min(g.turn, onSpot || pivot ? turnBig : g.arc) : g.turn,   /* on the move it goes round in an arc, with full steps */ step = clamp(wrap(want - heading), -most, most); int st = 1 - sw; vector<V2> foot_; corners(st, foot_, g.copEdge); auto stance = hull(foot_); V2 pS = centre(st), f = fwdOf(aimYaw), sd = sideOf(aimYaw, sw);
	double T = g.swing[1 - sw] + g.both, E = exp(w * T), dF = len / (E - 1), dS = g.width / (1 + E);              // where the capture point should sit when the next foot takes over
	double reach = len * g.reach[sw]; dF = len * g.reach[1 - sw] / (E - 1);
	auto deadbeat = [&](double r) { V2 end = pS + f * (reach + dF) + sd * (g.width - dS); double e = exp(w * r); V2 p = (end - xi * e) / (1 - e); return r < .06 ? V2(cop1) : p; };
	if (mode == SHIFT) {
		aimYaw = heading; f = fwdOf(aimYaw); sd = sideOf(aimYaw, sw); double E1 = exp(w * (g.swing[sw] + g.both)); V2 at = pS + sd * (g.width / (1 + E1)) + f * (len / (E1 - 1)) * .6; double r = max(.18, .55 - clock), e = exp(w * r); vector<V2> p; corners(0, p, .012); corners(1, p, .012);
		copWant = clip(hull(p), (at - xi * e) / (1 - e)); V2 miss = xi - at; if (!going && clock > .2) { settle(com); return; }
		if ((fabs(miss.dot(sd)) < .02 && clock > .25) || clock > 1.1) { aimYaw = heading + step; lift(sw); cop1 = copWant; }
		else return;
	}
	if (mode == DOUBLE) {
		double s = clamp(clock / g.both, 0., 1.); int next = 1 - sw; // the foot that just landed takes the weight
		if (catching && !going && !gathering && clock > .02) { const Choice c = choose(xi, w); if (c.foot < 0) { settle(com); return; } lift(c.foot); swT = c.secs; plan(com, vc, w); return; }
		if (gathering && !going && clock > gatherFrom) {      // out of a run it stands at the first chance: both feet down and its weight between them
			vector<V2> q; corners(0, q, gatherEdge); corners(1, q, gatherEdge); double out; clip(hull(q), xi, &out); if (out < 0 && vc.head<2>().norm() < .6) { settle(com); return; }
		}
		double fs = footLoad(next), ft = footLoad(1 - next); bool ready = ft > g.loadFirst * (fs + ft + 1) || clock > g.both + .2; if (clock >= g.both && ready) {
			vector<V2> q; corners(0, q, .025); corners(1, q, .025); double out; clip(hull(q), xi, &out); V2 gap = centre(0) - centre(1); bool square = fabs(gap.dot(fwdOf(heading))) < .16;
			if (!going && out < 0 && (square || gathering) && vc.head<2>().norm() < (gathering ? .6 : .25)) { settle(com); return; }      // out of a run it stands as soon as its weight is over its feet, however they are placed
			aimYaw = heading + step; lift(next); st = 1 - sw; foot_.clear(); corners(st, foot_, g.copEdge); stance = hull(foot_); pS = centre(st); f = fwdOf(aimYaw); sd = sideOf(aimYaw, sw); T = g.swing[1 - sw] + g.both; E = exp(w * T); reach = len * g.reach[sw]; dF = len * g.reach[1 - sw] / (E - 1); dS = g.width / (1 + E);
		} else {
			int keep = sw; sw = next; pS = centre(1 - next); f = fwdOf(heading); sd = sideOf(heading, next); T = g.swing[1 - next] + g.both; E = exp(w * T); reach = len * g.reach[sw]; dF = len * g.reach[1 - sw] / (E - 1); dS = g.width / (1 + E); vector<V2> q; corners(1 - next, q, g.copEdge); V2 p = clip(hull(q), deadbeat(max(0., g.both - clock) + g.swing[next] + .5 * g.both)); sw = keep; copWant = cop0 + (p - cop0) * (s * s * (3 - 2 * s)); return;
		}
	}
	// SWING
	const bool save = catching && !going && !gathering; if (save && clock < SWAP) { const Choice a = ifStep(sw, xi, w, clock); if (!swapped) { const Choice b = ifStep(1 - sw, xi, w); if (b.off < a.off - WORTH - INSIDE) { const int o = 1 - sw; const double *q = d->xpos + 3 * bCal[sw]; feetP[sw] = V3(q[0], q[1], flatZ); plant[sw] = true; swapped = true; lift(o); swT = b.secs; plan(com, vc, w); return; } } swT = max(clock + .06, min(swT, a.secs)); }
	double r = max(0., swT - clock), left = r + .5 * g.both; heading += clamp(wrap(aimYaw - heading), -.012, .012);
	V2 p = clip(stance, deadbeat(left)); if (g.toePress[st]) p = clip(stance, p + f * g.toePress[st]); cop1 = p; double sm = clamp(clock / .06, 0., 1.); copWant = clock < .06 && steps > 1 ? V2(copWant + (p - copWant) * sm) : p;
	if (going && !catching && !gathering) {      // the longer a step takes the further it has fallen: out of reach, so put the foot down sooner
		auto miss = [&](double T_) { V2 z = p + (xi - p) * exp(w * (max(0., T_ - clock) + .5 * g.both)) - f * dF * g.ahead[sw] + sd * dS * g.outward[sw] - pS; double a_ = z.dot(sd), b_ = z.dot(f), a = clamp(a_, .1, .62), b = clamp(b_, -g.backStep, max(.5, g.maxStep + .1)); return hypot(a_ - a, b_ - b) + max(0., (pS + sd * a + f * b - centre(sw)).norm() - FAST * (T_ - max(clock, .05))); };
		if (miss(swT) > MISS) { double top = 1e9, T_ = swT; for (double t = max(clock + .06, QUICK); t < swT; t += .02) { double k = miss(t) + WAIT * (swT - t); if (k < top) { top = k; T_ = t; } } if (top < miss(swT)) { swT = max(T_, swT - .03); hurried = true; r = max(0., swT - clock); left = r + .5 * g.both; } }
	}
	V2 xe = p + (xi - p) * exp(w * left), u = xe - f * dF * g.ahead[sw] + sd * dS * g.outward[sw]; if (save) u = xe + past(xi - p); V2 rel = u - pS; double lat = clamp(rel.dot(sd), .1, save ? WIDEST : .62), fo = clamp(rel.dot(f), -g.backStep, max(.5, g.maxStep + .1)); u = pS + f * fo + sd * lat; if (clock <= dt * 1.5) footAim = u; else if (r > g.aimLock) footAim += (u - footAim) * min(1., g.aimRate); u = footAim;
	feetR[sw] = Eigen::AngleAxisd(aimYaw, V3::UnitZ()).toRotationMatrix() * flatR[sw]; V2 heel = u - spin(aimYaw, offC[sw]);
	double q = max(r, .05); for (int i = 0; i < 2; i++) { if (clock < g.unload) { sa[i] = 0; } else if (r > .05) { double D = heel[i] - sr[i], j = 60 * D / (q * q * q) - 36 * sv[i] / (q * q) - 9 * sa[i] / q; sa[i] = clamp(sa[i] + j * dt, save || hurried ? -120. : -45., save || hurried ? 120. : 45.); } else { sa[i] = -sv[i] / .05; } sv[i] += sa[i] * dt; sr[i] += sv[i] * dt; }
	tilt += ((fo < -.05 ? g.backLean * min(-fo, g.backStep) : 0.) - tilt) * .08;                    // stepping backwards, bend forwards: hips only reach 30 degrees behind
	const double set_ = save || hurried ? .5 : .12;      // how fast a foot that is late is put down (m/s)
	double s = clamp(clock / swT, 0., 1.4), H = g.lift[sw], b = 16 * s * s * (1 - s) * (1 - s), db = 16 * (2 * s * (1 - s) * (1 - s) - 2 * s * s * (1 - s)) / swT, z0 = flatZ + (s >= 1 ? -set_ * (clock - swT) : 0);
	if (s >= 1) b = db = 0; sr[2] = z0 + H * b; sv[2] = s >= 1 ? -set_ : H * db; sa[2] = 0;
	if (s > g.landing && (footLoad(sw) > 40 || (s > 1.04 && d->xpos[3 * bCal[sw] + 2] < flatZ + .013)) && d->xpos[3 * bCal[sw] + 2] < flatZ + (s > 1.15 ? .07 : .025)) land();       // a few millimetres off the floor and late is down: put weight on it, rather than hang there and tip over
}

// The accelerations asked for, traded off so that the floor, which can only push on planted feet, can really provide them.
VectorXd MuscleBody::grounded(const VectorXd &bias, const vector<Col> &Fl) {
	const double rho = .2; int nf = Fl.size(); vector<int> R; for (int k = 0; k < n; k++) if (isRoot[k]) R.push_back(k);
	MatrixXd A0(6, n), K = MatrixXd::Zero(6, nf); VectorXd h0(6); for (int r = 0; r < 6; r++) { A0.row(r) = Mr.row(R[r]); h0[r] = bias[R[r]]; } for (int i = 0; i < nf; i++) for (int p = 0; p < Fl[i].k; p++) for (int r = 0; r < 6; r++) if (Fl[i].idx[p] == R[r]) K(r, i) = Fl[i].v[p];
	MatrixXd Hh = H + rho * A0.transpose() * A0; auto L = Hh.llt(); VectorXd q0 = L.solve(rhs - rho * A0.transpose() * h0); MatrixXd S = A0 * L.solve(A0.transpose()), W = rho * MatrixXd::Identity(6, 6) - rho * rho * S; VectorXd e = rho * (A0 * q0 + h0);
	MatrixXd P = K.transpose() * W * K; VectorXd c = -K.transpose() * e; for (int i = 0; i < nf; i++) P(i, i) += 1e-3 * rho; VectorXd &lam = lamF; if (lam.size() != nf) lam = VectorXd::Zero(nf); VectorXd g = P * lam + c;
	for (int it = 0; it < 150; it++) { double mv = 0; for (int i = 0; i < nf; i++) { double t = max(0., lam[i] - g[i] / P(i, i)) - lam[i]; if (t) { lam[i] += t; g += t * P.col(i); mv = max(mv, fabs(t)); } } if (mv < 1e-4) break; }
	return L.solve(rhs - rho * A0.transpose() * (h0 - K * lam));
}

const GaitInfo strideInfo[RunGait::N] = {{"stance", .14, .4, .02}, {"flight", .03, .2, .015}, {"speed", 1.2, 4, .15}, {"build", .5, 4, .3}, {"width", .06, .3, .02}, {"brake", 0, .4, .03}, {"ahead", .5, 1.6, .08}, {"side", .3, 2, .1}, {"lift", .06, .4, .03}, {"crouch", -.02, .14, .015}, {"lean", -.1, .5, .04}, {"copFrom", -.08, .06, .015}, {"copTo", -.04, .12, .015},
	{"balance", 8, 400, 15}, {"height", 8, 400, 15}, {"upright", .5, 80, 4}, {"pelvisHold", 1, 100, 5}, {"legHold", .003, 2, .05}, {"swingPull", 5, 300, 15}, {"swingStiff", 80, 1500, 80}, {"footPush", 60, 500, 30}, {"spring", 20, 400, 20}, {"economy", .002, .3, .01}, {"strict", .3, 20, .6}, {"turn", .05, .6, .04}, {"peak", .2, .7, .05}, {"fold", .4, 2.1, .1}, {"foldHold", .1, 60, 2}, {"landKnee", .05, .8, .06}, {"footTurn", .1, 60, 2}, {"heelDown", .2, 10, .5}, {"quick", 0, 1, .1}, {"footFlat", .3, 12, .8}, {"untwist", 0, 60, 2}, {"unroll", 0, 4, .1}, {"untwistRate", 1, 40, 2}, {"armHold", .02, 2, .1}, {"push", .3, 2.5, .15}, {"reachBack", .1, 1.6, .1}, {"toe", 0, .4, .03}, {"drive", 0, 8, .6}, {"leanIn", 0, .5, .05}, {"copyLegs", 0, 8, .3}, {"copyArms", 0, 6, .3}, {"copyTrunk", 0, 6, .3}, {"copyStiff", 80, 700, 40}, {"copyLand", -2, 5, .4}, {"cruise", .6, 1.6, .05}, {"ease", .1, 1.5, .1}};
// first what a stride needs for slowing down, then the planted steps, then what is only about stopping
static const char *STOPS[] = {"stance", "flight", "width", "brake", "ahead", "side", "lift", "crouch", "lean", "copFrom", "copTo", "balance", "height", "upright", "reachBack", "toe", "drive", "cruise"};
static const char *STEPS[] = {"width", "swing", "both", "maxStep", "crouch", "lean", "lift", "turn", "legHold", "swingPull", "swingStiff", "balance", "upright", "aimRate", "aimLock", "landing", "ahead", "outward", "heightHold", "footPush", "pelvisHold", "loadFirst", "backStep", "toePress"};
static const int NS = sizeof STOPS / sizeof *STOPS, NP = sizeof STEPS / sizeof *STEPS;
double *StopGait::at(int i) {
	if (i >= NS + NP) return &begin + (i - NS - NP); if (i < NS) { for (int j = 0; j < RunGait::N; j++) if (!strcmp(STOPS[i], strideInfo[j].name)) return stride.data() + j; return nullptr; }
	string n = STEPS[i - NS]; for (int j = 0; j < Gait::N; j++) if (n == gaitInfo[j].name || n + "_r" == gaitInfo[j].name) return step.data() + j; return nullptr;
}
void StopGait::set(const double *x) { for (int i = 0; i < N; i++) *at(i) = x[i]; for (int j = 0; j + 1 < Gait::N; j++) { string a = gaitInfo[j].name; if (a.size() > 2 && a.substr(a.size() - 2) == "_r") step.data()[j + 1] = step.data()[j]; } }      // both legs alike
const GaitInfo stopInfo[StopGait::N] = {{"stance", .12, .45, .025}, {"flight", .02, .2, .015}, {"width", .06, .36, .03}, {"brake", 0, 1, .06}, {"ahead", .5, 2.2, .1}, {"side", .3, 2, .1}, {"lift", .04, .4, .03}, {"crouch", -.02, .22, .02}, {"lean", -.4, .5, .06}, {"copFrom", -.08, .08, .015}, {"copTo", -.08, .12, .015}, {"balance", 8, 400, 20}, {"height", 8, 400, 20}, {"upright", .5, 80, 4}, {"reachBack", .1, 1.6, .1}, {"toe", 0, .5, .03}, {"drive", 0, 10, .7}, {"cruise", .5, 2.2, .08},
	{"s_width", .1, .4, .03}, {"s_swing", .16, .6, .04}, {"s_both", .02, .4, .04}, {"s_maxStep", .1, 1.1, .08}, {"s_crouch", 0, .22, .02}, {"s_lean", -.4, .4, .05}, {"s_lift", .01, .16, .015}, {"s_turn", .05, .5, .05}, {"s_legHold", .003, 3, .08}, {"s_swingPull", 5, 400, 30}, {"s_swingStiff", 80, 1200, 100}, {"s_balance", 8, 400, 25}, {"s_upright", .5, 80, 4}, {"s_aimRate", .02, 1, .12}, {"s_aimLock", .02, .25, .03}, {"s_landing", .3, .95, .08}, {"s_ahead", -1, 3, .2}, {"s_outward", -.5, 3.5, .25}, {"s_heightHold", 8, 200, 12}, {"s_footPush", 20, 400, 25}, {"s_pelvisHold", 1, 100, 5}, {"s_loadFirst", 0, .95, .1}, {"s_backStep", .1, .6, .04}, {"s_toePress", -.06, .1, .015},
	{"begin", .5, 6, .25}, {"early", -.3, 1.2, .08}, {"least", 0, 1, .06}, {"toWalk", .3, 2.6, .12}, {"even", .08, 1, .06}, {"drop", 1, 12, .7}, {"walkOut", 0, .6, .06}, {"cap", 1, 8, .5}, {"fore", .3, 1.6, .1}};
const GaitInfo gaitInfo[Gait::N] = {{"width", .1, .34, .03}, {"swing_r", .18, .8, .06}, {"swing_l", .18, .8, .06}, {"both", .02, .5, .05}, {"maxStep", .1, 1.1, .06}, {"crouch", 0, .15, .02}, {"lean", -.25, .5, .06}, {"lift_r", .01, .14, .015}, {"lift_l", .01, .14, .015}, {"turn", .05, .5, .05}, {"legHold", .003, 3, .08}, {"speed", .15, 2.6, .1},
	{"swingPull", 5, 400, 30}, {"swingStiff", 80, 1200, 100}, {"balance", 8, 400, 20}, {"upright", .5, 80, 4}, {"aimRate", .02, 1, .12}, {"aimLock", .02, .25, .03}, {"unload", 0, .16, .02}, {"landing", .3, .95, .08}, {"ahead_r", -1, 3, .25}, {"ahead_l", -1, 3, .25}, {"outward_r", -.5, 3.5, .25}, {"outward_l", -.5, 3.5, .25}, {"copEdge", -.005, .03, .005}, {"heightHold", 8, 160, 10}, {"hipDrop", -.25, .35, .05}, {"footPush", 20, 260, 20},
	{"pelvisHold", 1, 100, 5}, {"pelvisStiff", 10, 200, 15}, {"loadFirst", 0, .95, .1}, {"stepEdge", -.01, .04, .005}, {"backStep", .1, .6, .04}, {"backLean", 0, 2.5, .2}, {"economy", .002, .6, .03}, {"straight_r", 0, 1, .2}, {"straight_l", 0, 1, .2}, {"tall_r", -.06, .04, .01}, {"tall_l", -.06, .04, .01}, {"sway_r", -.3, .5, .06}, {"sway_l", -.3, .5, .06}, {"bend_r", -.3, .6, .06}, {"bend_l", -.3, .6, .06}, {"toePress_r", -.06, .1, .015}, {"toePress_l", -.06, .1, .015}, {"whole", 0, 1, .25}, {"strict", .3, 20, .5}, {"reach_r", -.5, 2, .2}, {"reach_l", -.5, 2, .2}, {"noHeel_r", 0, .19, .03}, {"noHeel_l", 0, .19, .03}, {"level", .5, 8, .4}, {"arc", .04, .3, .03}};

// Movement and muscles chosen together: the accelerations asked for (H, rhs) are traded off knowing what each muscle has left and
// that the floor only pushes, so a missing muscle changes how it moves instead of being discovered too late.
// A muscle crosses a few joints only, so its column stays a short list, and only those that come on or go off between rounds change K.
void MuscleBody::solveWhole(VectorXd rest, const double *stillBias) {
	int N = C.size(); for (int j = 0; j < nv; j++) if (col[j] >= 0) rest[col[j]] += gv[j] * (d->qfrc_bias[j] - stillBias[j]);   // the swing of moving limbs
	VectorXd Dr = VectorXd::Zero(n); for (int j = 0; j < nv; j++) if (col[j] >= 0) Dr[col[j]] += gv[j] * gv[j] * m->dof_damping[j];
	LLT<MatrixXd> L(H); VectorXd need = Mr * L.solve(rhs) + rest; MatrixXd W = Mr, P = MatrixXd::Zero(n, n); L.matrixL().solveInPlace(W); P.selfadjointView<Lower>().rankUpdate(W.transpose()); for (int k = 0; k < n; k++) P(k, k) += (isRoot[k] ? 1 / .36 : Mr(k, k) * 20 + .4 * Dr[k] + 1e-3) / (run ? stride.strict : now().strict); // a missing newton-metre costs what it does to the movement
	LLT<MatrixXd> Lp(P); const double e0 = run ? stride.economy : now().economy, s0 = e0 * .75;
	vector<int> id; for (int i = 0; i < N; i++) if (i >= nu || (health[i] > 0 && seized[i] <= 0 && C[i].k)) id.push_back(i); int na = id.size(); VectorXd e(na), ub(na), off(na), v(na), u(na), t(na);
	for (int j = 0; j < na; j++) { bool mus = id[j] < nu; e[j] = mus ? e0 + s0 : 4e-3; ub[j] = mus ? health[id[j]] : 30; off[j] = mus ? s0 * d->act[id[j]] / e[j] : 0; }
	auto At = [&](const VectorXd &z, VectorXd &r) { for (int j = 0; j < na; j++) { const Col &c = C[id[j]]; double s = 0; for (int p = 0; p < c.k; p++) s += c.v[p] * z[c.idx[p]]; r[j] = s; } };
	if (yw.size() != n) yw = VectorXd::Zero(n); VectorXd z = Lp.matrixU().solve(yw), Pz = P.selfadjointView<Lower>() * z - need; At(z, v); v = v.cwiseQuotient(e) + off; const double tol = 1e-4 * (1 + Lp.matrixL().solve(need).cwiseAbs().maxCoeff()); vector<char> in(na, 0); MatrixXd K = P; double *k_ = K.data();
	for (iters = 0; iters < 30; iters++) {
		t = v.cwiseMax(0.).cwiseMin(ub); VectorXd g = Pz; for (int j = 0; j < na; j++) if (t[j]) { const Col &c = C[id[j]]; for (int p = 0; p < c.k; p++) g[c.idx[p]] += c.v[p] * t[j]; }
		if (Lp.matrixL().solve(g).cwiseAbs().maxCoeff() < tol) break;
		for (int j = 0; j < na; j++) { char on = v[j] > 0 && v[j] < ub[j]; if (on == in[j]) continue; in[j] = on; const Col &c = C[id[j]]; for (int p = 0; p < c.k; p++) { const double s = (on ? 1 : -1) * c.v[p] / e[j]; const int r = c.idx[p]; for (int q = 0; q < c.k; q++) if (c.idx[q] <= r) k_[c.idx[q] * n + r] += s * c.v[q]; } }
		L.compute(K.selfadjointView<Lower>()); VectorXd dz = -L.solve(g), Pd = P.selfadjointView<Lower>() * dz; At(dz, u); const double c0 = dz.dot(Pz), c1 = dz.dot(Pd);
		auto slope = [&](double q) { return c0 + q * c1 + (u.array() * (v + q * u.cwiseQuotient(e)).array().max(0.).min(ub.array())).sum(); }; double q = 1; if (slope(1) > 0) { double l = 0, h = 1; for (int i = 0; i < 50; i++) { q = .5 * (l + h); if (slope(q) < 0) l = q; else h = q; } } z += q * dz; Pz += q * Pd; v += q * u.cwiseQuotient(e);
	}
	yw = Lp.matrixU() * z; t = v.cwiseMax(0.).cwiseMin(ub); a.setZero(nu); VectorXd f = -rest; floorN = 0; for (int j = 0; j < na; j++) { const Col &c = C[id[j]]; for (int p = 0; p < c.k; p++) f[c.idx[p]] += c.v[p] * t[j]; if (id[j] < nu) a[id[j]] = t[j]; else floorN += 100 * t[j]; } jointAcc = Mr.llt().solve(f); asked = need; resid = need - rest - f;
}

void unpair(mjModel *m, const std::vector<char> &gone) { for (int p = 0; p < m->npair; p++) if (gone[m->geom_bodyid[m->pair_geom1[p]]] || gone[m->geom_bodyid[m->pair_geom2[p]]]) m->pair_margin[p] = -1, m->pair_gap[p] = 1; }      // seen as before, but pushes only when a metre deep: what is gone stops nothing
std::vector<int> halveModel(mjModel *m, mjData *scratch, std::vector<char> &gone) {
	gone.assign(m->nbody, 0); int hips = mj_name2id(m, mjOBJ_BODY, "pelvis"); gone[hips] = 1; for (int k = hips + 1; k < m->nbody; k++) if (gone[m->body_parentid[k]]) gone[k] = 1; for (const char *n : {"sacrum", "lumbar5", "lumbar4"}) { int k = mj_name2id(m, mjOBJ_BODY, n); if (k > 0) gone[k] = 2; }
	for (int k = 1; k < m->nbody; k++) if (gone[k]) { double f = gone[k] == 2 ? .15 : .03; m->body_mass[k] *= f; for (int j = 0; j < 3; j++) m->body_inertia[3 * k + j] *= std::max(f, .1); }
	for (int g = 0; g < m->ngeom; g++) if (gone[m->geom_bodyid[g]]) m->geom_contype[g] = m->geom_conaffinity[g] = 0; unpair(m, gone); mj_setConst(m, scratch); int sacrum = mj_name2id(m, mjOBJ_BODY, "sacrum");
	std::vector<int> cut; for (int i = 0; i < m->nu; i++) { if (m->actuator_trntype[i] != mjTRN_TENDON) continue; int t = m->actuator_trnid[2 * i]; for (int k = m->tendon_adr[t]; k < m->tendon_adr[t] + m->tendon_num[t]; k++) if (m->wrap_type[k] == mjWRAP_SITE) { int b_ = m->site_bodyid[m->wrap_objid[k]]; if (gone[b_] == 1 || b_ == sacrum) { cut.push_back(i); break; } } } return cut;
}
