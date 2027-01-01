#include "abilities.h"
#include <cstdint>
#include <mutex>
#include <map>
#include <algorithm>
#include <cmath>
using namespace Eigen; using namespace std; typedef map<string, double> Pose;
namespace {
// Put the scratch body in a pose, then ask how much of a given load the chosen joints can hold.
struct Rig {
	MuscleBody &b; const mjModel *m; mjData *d; VectorXd f0, g, grav; vector<int> dof; MatrixXd R; const char *Z[2] = {"_r", "_l"}; const VectorXd &health, &seized;
	Rig(MuscleBody &B, const VectorXd &h, const VectorXd &s) : b(B), m(B.m), d(B.x), health(h), seized(s) {}
	int joint(string n) const { int i = b.jointIndex(n); if (i < 0 && n.size() > 2) i = b.jointIndex(n.substr(0, n.size() - 2)); return i; }   // a few right-hand joints have no _r
	void pose(const Pose &p, const vector<string> &joints) {
		VectorXd q = b.qr; for (auto &k : p) { int i = joint(k.first); if (i >= 0) q[i] = k.second * M_PI / 180; } VectorXd keep = b.gv; vector<double> full(m->nq); b.full(q, full.data()); VectorXd gv = b.gv;
		mju_copy(d->qpos, full.data(), m->nq); mju_zero(d->qvel, m->nv); mju_zero(d->act, m->na); mj_forward(m, d); f0 = Map<VectorXd>(d->actuator_force, m->nu); mju_fill(d->act, 1, m->na); mj_fwdActuation(m, d); g = Map<VectorXd>(d->actuator_force, m->nu) - f0;
		dof.clear(); vector<int> row(b.n, -1); for (auto &j : joints) { int i = joint(j); if (i >= 0) { row[i] = dof.size(); dof.push_back(i); } }
		R = MatrixXd::Zero(dof.size(), m->nu); grav = VectorXd::Zero(dof.size());
		for (int i = 0; i < m->nu; i++) for (int k = 0; k < d->moment_rownnz[i]; k++) { int j = d->moment_colind[d->moment_rowadr[i] + k], c = b.col[j]; if (c >= 0 && row[c] >= 0) R(row[c], i) += d->actuator_moment[d->moment_rowadr[i] + k] * gv[j]; }
		for (int j = 0; j < m->nv; j++) { int c = b.col[j]; if (c >= 0 && row[c] >= 0) grav[row[c]] += gv[j] * (d->qfrc_bias[j] - d->qfrc_passive[j]); } b.gv = gv; jv = gv; b.gv = keep;
	}
	VectorXd jv;
	VectorXd push(int body, Vector3d at, Vector3d dir) const { vector<double> J(3 * m->nv); mj_jac(m, d, J.data(), nullptr, at.data(), body); VectorXd r = VectorXd::Zero(dof.size()); for (int j = 0; j < m->nv; j++) for (size_t k = 0; k < dof.size(); k++) if (b.col[j] == dof[k]) for (int c = 0; c < 3; c++) r[k] += J[c * m->nv + j] * dir[c] * jv[j]; return r; }
	int body(const string &n) const { return mj_name2id(m, mjOBJ_BODY, n.c_str()); }
	// smallest leftover (in units of `slack` newton-metres) with the muscles that remain; extra columns can only push
	double leftover(VectorXd need, const MatrixXd *extra, double total, double slack) const {
		int n = dof.size(), ne = extra ? extra->cols() : 0, nr = n + (ne ? 1 : 0); vector<int> use; for (int i = 0; i < m->nu; i++) if (R.col(i).cwiseAbs().maxCoeff() > 1e-6) use.push_back(i);
		MatrixXd A(nr, use.size() + ne); VectorXd ub(A.cols()), t = need - R * f0; A.setZero();
		for (size_t k = 0; k < use.size(); k++) { int i = use[k]; VectorXd c = R.col(i) * g[i]; if (seized[i] > 0) { t -= c; ub[k] = 0; } else ub[k] = health[i]; A.col(k).head(n) = c / slack; }
		VectorXd y = VectorXd::Zero(nr); y.head(n) = t / slack; if (ne) { for (int k = 0; k < ne; k++) { A.col(use.size() + k).head(n) = extra->col(k) / slack; A(n, use.size() + k) = 20; ub[use.size() + k] = 1e3; } y[n] = 20 * total; }
		const double e = 2e-4; VectorXd z = VectorXd::Zero(nr), v = VectorXd::Zero(A.cols()), a, r;
		for (int it = 0; it < 60; it++) {
			a = v.cwiseMax(0).cwiseMin(ub); r = z - y + A * a; if (r.cwiseAbs().maxCoeff() < 1e-5 * (1 + y.cwiseAbs().maxCoeff())) break;
			MatrixXd K = MatrixXd::Identity(nr, nr); for (int i = 0; i < v.size(); i++) if (v[i] > 0 && v[i] < ub[i]) K.noalias() += A.col(i) * A.col(i).transpose() / e; VectorXd dz = -K.llt().solve(r), u = A.transpose() * dz / e;
			auto slope = [&](double s) { return dz.dot(z + s * dz - y) + e * u.dot((v + s * u).cwiseMax(0).cwiseMin(ub)); }; double s = 1; if (slope(1) > 0) { double l = 0, h = 1; for (int k = 0; k < 30; k++) { s = .5 * (l + h); (slope(s) < 0 ? l : h) = s; } } z += s * dz; v += s * u;
		}
		a = v.cwiseMax(0).cwiseMin(ub); return (A * a - y).head(n).cwiseAbs().maxCoeff();
	}
	template <class F> static double most(F left, double hi) { if (left(0.) > 1) return 0; double lo = 0; if (left(hi) <= 1) return hi; for (int k = 0; k < 9; k++) { double t = .5 * (lo + hi); (left(t) <= 1 ? lo : hi) = t; } return lo; }
};
const int STAGES = 13;
int stages(const mjModel *m) { return mj_name2id(m, mjOBJ_BODY, "low_humerus_r") > 0 ? STAGES + 4 : STAGES; }
void stage(int at, MuscleBody &b, const VectorXd &health, const VectorXd &seized, Abilities &r) {      // one piece of the measuring at a time, so it can be spread over many ticks: for each side leg, step, arm, two pairs of fingers... and the trunk
	if (at == 0) r = Abilities{}; Rig k(b, health, seized); double W = mj_getTotalmass(b.m) * 9.81;
	if (at < 12) { int z = at / 6, what = at % 6;
		string s = k.Z[z]; double sg = z ? -1 : 1; vector<string> leg{"hip_flexion" + s, "hip_adduction" + s, "hip_rotation" + s, "knee_angle" + s, "ankle_angle" + s, "subtalar_angle" + s, "mtp_angle" + s};
		// stand on it: knee at 30 degrees, the floor pushes up anywhere under the foot
		if (what == 0) { k.pose({{leg[0], 16}, {leg[3], 30}, {leg[4], 13}, {leg[1], 6}}, leg); vector<VectorXd> cs; for (int g : b.foot) { int bd = b.m->geom_bodyid[g]; if (b.m->geom_type[g] != mjGEOM_CAPSULE || bd != k.body("calcn" + s)) continue; for (int e = -1; e < 2; e += 2) { Vector3d p; for (int c = 0; c < 3; c++) p[c] = b.x->geom_xpos[3 * g + c] + e * b.x->geom_xmat[9 * g + 3 * c + 2] * b.m->geom_size[3 * g + 1]; cs.push_back(k.push(bd, p, Vector3d(0, 0, W))); } }
		MatrixXd E(k.dof.size(), cs.size()); for (size_t i = 0; i < cs.size(); i++) E.col(i) = cs[i]; r.support[z] = Rig::most([&](double t) { return k.leftover(k.grav, &E, t, 4); }, 4); }
		// swing it: hold the thigh up with the knee bent, then the leg forward with the knee nearly straight
		if (what == 1) { k.pose({{leg[0], 40}, {leg[3], 65}, {leg[4], 5}}, leg); double up = Rig::most([&](double t) { return k.leftover(k.grav * t, nullptr, 0, 3); }, 6); k.pose({{leg[0], 28}, {leg[3], 12}, {leg[4], 5}}, leg); double fw = Rig::most([&](double t) { return k.leftover(k.grav * t, nullptr, 0, 3); }, 6); r.step[z] = min(up, fw); }
		// arm out in front: how hard can the hand push up, and across
		vector<string> arm{"elv_angle" + s, "shoulder_elv" + s, "shoulder_rot" + s, "elbow_flexion" + s}; if (what == 2 || what == 3) { k.pose({{arm[0], 75}, {arm[1], 75}, {arm[2], 10}, {arm[3], 45}, {"pro_sup" + s, 20}}, arm); int h = k.body("thirdmc" + s); Vector3d at = Map<Vector3d>(b.x->xpos + 3 * h);
		VectorXd vu = k.push(h, at, {0, 0, 1}), vs = k.push(h, at, {sg, 0, 0}); if (what == 2) r.lift[z] = Rig::most([&](double t) { return k.leftover(k.grav + vu * t, nullptr, 0, 1.5); }, 400); if (what == 3) r.side[z] = Rig::most([&](double t) { return k.leftover(k.grav + vs * t, nullptr, 0, 1.5); }, 400); }
		// close the hand: force of each finger against something held in the palm
		if (what > 3) for (string f : what == 4 ? vector<string>{"2", "3"} : vector<string>{"4", "5"}) { vector<string> fj{"mcp" + f + "_flexion" + s, "pm" + f + "_flexion" + s}; k.pose({{fj[0], 45}, {fj[1], 60}}, fj); if (k.dof.size() < 2) continue; int fb = k.body("distph" + f + s); Vector3d p = Map<Vector3d>(b.x->xpos + 3 * fb); Matrix<double, 3, 3, RowMajor> M = Map<Matrix<double, 3, 3, RowMajor>>(b.x->xmat + 9 * fb); Vector3d dir(0, 0, 0); double best = 0;
			for (int c = 0; c < 3; c++) for (int e = -1; e < 2; e += 2) { VectorXd v = k.push(fb, p, M.col(c) * e); double sc = v.minCoeff(); if (sc > best) { best = sc; dir = M.col(c) * e; } } if (best <= 0) continue; VectorXd v = k.push(fb, p, dir); r.squeeze[z] += Rig::most([&](double t) { return k.leftover(k.grav + v * t, nullptr, 0, .6); }, 400); }
	return; }
	if (at > 12) {      // the lower pair: how hard each hand can push up, and across. Its fingers don't move by themselves, so its grip goes with the arm
		int z = (at - 13) / 2, what = (at - 13) % 2; string s = k.Z[z]; double sg = z ? -1 : 1; r.arms = 4; vector<string> arm{"low_elv_angle" + s, "low_shoulder_elv" + s, "low_shoulder_rot" + s, "low_elbow_flexion" + s}; k.pose({{arm[0], 75}, {arm[1], 75}, {arm[2], 10}, {arm[3], 45}, {"low_pro_sup" + s, 20}}, arm); int h = k.body("low_thirdmc" + s); Vector3d p = Map<Vector3d>(b.x->xpos + 3 * h); VectorXd v = k.push(h, p, what ? Vector3d(sg, 0, 0) : Vector3d(0, 0, 1));
		(what ? r.side : r.lift)[2 + z] = Rig::most([&](double t) { return k.leftover(k.grav + v * t, nullptr, 0, 1.5); }, 400); return; }
	vector<string> tr{"flex_extension", "lat_bending", "axial_rotation"}; k.pose({{"flex_extension", -20}}, tr); r.trunk = Rig::most([&](double t) { return k.leftover(k.grav * t, nullptr, 0, 6); }, 12);
}
Abilities raw(MuscleBody &b, const VectorXd &health, const VectorXd &seized) { Abilities r{}; for (int i = 0; i < stages(b.m); i++) stage(i, b, health, seized, r); return r; }
}
static std::map<uint64_t, Abilities> wholes; static std::mutex wholesLock;      // what each kind of body can do unhurt
static uint64_t kindOf(const mjModel *m) { uint64_t h = 1469598103934665603ull; for (int i = 0; i < m->nnames; i++) h = (h ^ (unsigned char)m->names[i]) * 1099511628211ull; return h; }      // told apart by the names of its parts: every copy of a model has the same
void measureWhole(const mjModel *m, const vector<double> &stand) { const uint64_t kind = kindOf(m); { std::lock_guard<std::mutex> l(wholesLock); if (wholes.count(kind)) return; } MuscleBody b; b.init(m); VectorXd q = Map<const VectorXd>(stand.data(), stand.size()); b.start(q); const Abilities w = raw(b, VectorXd::Ones(b.nu), VectorXd::Zero(b.nu)); std::lock_guard<std::mutex> l(wholesLock); wholes[kind] = w; }
static Abilities wholeOf(MuscleBody &b) {
	const uint64_t kind = kindOf(b.m); { std::lock_guard<std::mutex> l(wholesLock); auto f = wholes.find(kind); if (f != wholes.end()) return f->second; }
	const Abilities w = raw(b, VectorXd::Ones(b.nu), VectorXd::Zero(b.nu)); std::lock_guard<std::mutex> l(wholesLock); return wholes[kind] = w;
}
static Abilities compare(MuscleBody &b, Abilities r) {
	const Abilities w = wholeOf(b); auto f = [](double x, double y) { return y > 1e-9 ? min(1., x / y) : 0; };
	for (int z = 0; z < 2; z++) { r.leg[z] = f(r.support[z], w.support[z]); r.step[z] = f(r.step[z], w.step[z]); r.reach[z] = f(r.lift[z], w.lift[z]); r.swing[z] = f(r.side[z], w.side[z]); r.grip[z] = f(r.squeeze[z], w.squeeze[z]); } for (int z = 2; z < w.arms; z++) { r.reach[z] = f(r.lift[z], w.lift[z]); r.swing[z] = f(r.side[z], w.side[z]); r.grip[z] = r.reach[z]; } r.arms = w.arms; r.upright = f(r.trunk, w.trunk); return r;
}
Abilities measure(MuscleBody &b) { return compare(b, raw(b, b.health, b.seized)); }
Abilities unhurt(MuscleBody &b) { return compare(b, wholeOf(b)); }
bool measureSome(MuscleBody &b, int &at, Abilities &part, Abilities &out) { stage(at, b, b.health, b.seized, part); if (++at < stages(b.m)) return false; out = compare(b, part); at = -1; return true; }
