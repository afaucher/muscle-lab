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

void MuscleBody::prepare(mjModel *m, double mu) {
	for (int g = 0; g < m->ngeom; g++) {
		bool foot = isFoot(nameOf(m, mjOBJ_GEOM, g)), floor = m->geom_type[g] == mjGEOM_PLANE || (m->geom_bodyid[g] == 0 && m->geom_group[g] == 0), body = m->geom_group[g] == 4 && !foot;
		m->geom_contype[g] = foot || body; m->geom_conaffinity[g] = floor;
		if (foot || floor || body) { m->geom_condim[g] = 3; m->geom_friction[3 * g] = body ? .7 : mu; }
	}
}
MuscleBody::~MuscleBody() { if (d) mj_deleteData(d); if (x) mj_deleteData(x); }
bool MuscleBody::init(const mjModel *model) {
	m = model; d = mj_makeData(m); x = mj_makeData(m); if (!d || !x) return false;
	nv = m->nv; nu = m->nu; sub = (int)lround(dt / m->opt.timestep);
	dep.assign(m->njnt, -1); for (int e = 0; e < m->neq; e++) dep[m->eq_obj1id[e]] = e;
	for (int j = 0; j < m->njnt; j++) if (dep[j] < 0) ind.push_back(j);
	n = ind.size(); col.assign(nv, -1); gv = VectorXd::Zero(nv); for (int k = 0; k < n; k++) { col[ind[k]] = k; gv[ind[k]] = 1; }
	for (int r = 0; r < 4; r++) for (int j = 0; j < nv; j++) if (dep[j] >= 0) { int j2 = m->eq_obj2id[dep[j]]; if (j2 >= 0) col[j] = col[j2]; }
	isRoot.assign(n, 0); for (int k = 0; k < n; k++) isRoot[k] = nameOf(m, mjOBJ_JOINT, ind[k]).rfind("root", 0) == 0;
	for (int g = 0; g < m->ngeom; g++) if (isFoot(nameOf(m, mjOBJ_GEOM, g))) foot.push_back(g);
	auto B = [&](const char *s) { return mj_name2id(m, mjOBJ_BODY, s); };
	bTorso = B("torso"); bHead = B("head"); bCal[0] = B("calcn_r"); bCal[1] = B("calcn_l"); bTal[0] = B("talus_r"); bTal[1] = B("talus_l");
	health = VectorXd::Ones(nu); seized = VectorXd::Zero(nu); a = VectorXd::Zero(nu); Mr.resize(n, n); H.resize(n, n); rhs.resize(n);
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
	double cx = 0; for (int g : foot) cx += d->geom_xpos[3 * g] / foot.size(); support = V3(cx, d->subtree_com[1], 0); torso0 = rot(d->xmat + 9 * bTorso);
	y.resize(0); worst = 0; active = true; pushes.clear(); comerr.setZero(); return q;
}
MatrixXd MuscleBody::reduce(const vector<double> &jac, int rows) const { MatrixXd R = MatrixXd::Zero(rows, n); for (int j = 0; j < nv; j++) if (col[j] >= 0 && gv[j]) for (int r = 0; r < rows; r++) R(r, col[j]) += jac[r * nv + j] * gv[j]; return R; }
void MuscleBody::addTask(const MatrixXd &K, const VectorXd &acc, double w) { H.noalias() += w * K.transpose() * K; rhs.noalias() += w * K.transpose() * acc; }
void MuscleBody::tick(const VectorXd &qt, double drop) {
	mj_forward(m, d);
	if (!active) { for (int i = 0; i < nu; i++) d->ctrl[i] = seized[i]; a = seized; }
	else {
		VectorXd qi(n), vi(n), tmp(nv); for (int k = 0; k < n; k++) { qi[k] = d->qpos[ind[k]]; vi[k] = d->qvel[ind[k]]; } full(qi, tmp.data());
		Map<VectorXd> qv(d->qvel, nv); auto lim = [](V3 v, double l) { return V3(v.cwiseMax(-l).cwiseMin(l)); };
		H.setZero(); rhs.setZero(); vector<double> Jp(3 * nv), Jr(3 * nv);
		auto mul = [&](const vector<double> &K) { V3 r = V3::Zero(); for (int i = 0; i < 3; i++) for (int j = 0; j < nv; j++) r[i] += K[i * nv + j] * d->qvel[j]; return r; };
		for (int k = 0; k < 2; k++) {
			int b = bCal[k]; mj_jacBody(m, d, Jp.data(), Jr.data(), b);
			addTask(reduce(Jp, 3), -20 * mul(Jp) + lim(100 * (feetP[k] - Map<V3>(d->xpos + 3 * b)), 20), 300); addTask(reduce(Jr, 3), -20 * mul(Jr) + lim(100 * turn(rot(d->xmat + 9 * b), feetR[k]), 20), 30);
		}
		mj_jacSubtreeCom(m, d, Jp.data(), 0); V3 com = Map<V3>(d->subtree_com), vc = mul(Jp), tgt(support[0], support[1], com0[2] - drop); comerr = com - tgt; worst = max(worst, comerr.head<2>().norm());
		double h = max(.4, com[2]), w2 = 9.81 / h; V3 acc(0, 0, clamp(40 * (tgt[2] - com[2]) - 12 * vc[2], -5., 8.));
		for (int k = 0; k < 2; k++) { double cp = com[k] + vc[k] / sqrt(w2), cop = clamp(cp + kcp * (cp - tgt[k]), lo[k] + edge, hi[k] - edge); acc[k] = w2 * (com[k] - cop); }
		addTask(reduce(Jp, 3), acc, 60);
		mj_jacBody(m, d, nullptr, Jr.data(), bTorso); addTask(reduce(Jr, 3), 40 * turn(rot(d->xmat + 9 * bTorso), torso0) - 12 * mul(Jr), 8);
		for (int k = 0; k < n; k++) { double f = isRoot[k] ? 0 : 1; H(k, k) += f + 9e-4; rhs[k] += f * (60 * (qt[k] - qi[k]) - 13 * vi[k]); }
		VectorXd qdd = H.llt().solve(rhs);
		// what the joints need, and what each muscle could give, both judged at zero speed so natural damping stays in the loop
		vector<double> M(nv * nv); mj_fullM(m, d, M.data()); Mr.setZero(); for (int i = 0; i < nv; i++) if (col[i] >= 0 && gv[i]) for (int j = 0; j < nv; j++) if (col[j] >= 0) Mr(col[i], col[j]) += gv[i] * M[i * nv + j] * gv[j];
		mju_copy(x->qpos, d->qpos, m->nq); mju_zero(x->qvel, nv); mju_zero(x->act, m->na); mj_forward(m, x); VectorXd f0 = Map<VectorXd>(x->actuator_force, nu); mju_fill(x->act, 1, m->na); mj_fwdActuation(m, x);
		VectorXd Dr = VectorXd::Zero(n), need = Mr * qdd; for (int j = 0; j < nv; j++) if (col[j] >= 0) { Dr[col[j]] += gv[j] * gv[j] * m->dof_damping[j]; need[col[j]] += gv[j] * (x->qfrc_bias[j] - x->qfrc_passive[j]); }
		C.resize(nu); double acc2[256];
		for (int i = 0; i < nu; i++) {
			Col &c = C[i]; c.k = 0; double g = x->actuator_force[i] - f0[i]; int ad = d->moment_rowadr[i];
			for (int r = 0; r < d->moment_rownnz[i]; r++) {
				int j = d->moment_colind[ad + r], q = col[j]; double v = d->actuator_moment[ad + r] * gv[j]; if (q < 0 || !v) continue;
				int p = 0; while (p < c.k && c.idx[p] != q) p++; if (p == c.k) { if (c.k == 64) continue; c.idx[c.k] = q; c.v[c.k++] = 0; } c.v[p] += v;
			}
			for (int p = 0; p < c.k; p++) { need[c.idx[p]] -= c.v[p] * f0[i]; if (seized[i] > 0) need[c.idx[p]] -= c.v[p] * g; c.v[p] *= seized[i] > 0 ? 0 : g; }
		}
		for (int k = 0; k < n; k++) if (!isRoot[k]) need[k] += .05 * Dr[k] * 60 * (qt[k] - qi[k]);
		for (int g : foot) if (m->geom_type[g] == mjGEOM_CAPSULE) for (int s = -1; s < 2; s += 2) {
			double p[3]; for (int k = 0; k < 3; k++) p[k] = d->geom_xpos[3 * g + k] + s * d->geom_xmat[9 * g + 3 * k + 2] * m->geom_size[3 * g + 1]; p[2] -= m->geom_size[3 * g]; if (p[2] > .03) continue;
			mj_jac(m, d, Jp.data(), nullptr, p, m->geom_bodyid[g]); MatrixXd K = reduce(Jp, 3); double e = mu * .7, E[4][2] = {{e, 0}, {-e, 0}, {0, e}, {0, -e}};
			for (auto &t : E) { Col c; c.k = 0; for (int k = 0; k < n; k++) { double v = 100 * (K(0, k) * t[0] + K(1, k) * t[1] + K(2, k)); if (v && c.k < 64) { c.idx[c.k] = k; c.v[c.k++] = v; } } C.push_back(c); }
		}
		VectorXd w(n); for (int k = 0; k < n; k++) w[k] = isRoot[k] ? .6 : 1 / sqrt(Mr(k, k) * 20 + .4 * Dr[k] + 1e-3);
		for (Col &c : C) for (int p = 0; p < c.k; p++) c.v[p] *= w[c.idx[p]];
		int N = C.size(); VectorXd prev = VectorXd::Zero(N), ub = VectorXd::Constant(N, 30.), out; for (int i = 0; i < nu; i++) { prev[i] = d->act[i]; ub[i] = seized[i] > 0 ? 0 : health[i]; }
		solve(need.cwiseProduct(w), prev, ub, nu, out); floorN = 100 * out.tail(N - nu).sum(); a = out.head(nu); for (int i = 0; i < nu; i++) if (seized[i] > 0) a[i] = 1;
		for (int i = 0; i < nu; i++) { double tau = a[i] > d->act[i] ? .015 : .05; d->ctrl[i] = clamp(d->act[i] + (a[i] - d->act[i]) * max(tau / dt, 1.), 0., 1.); }
	}
	for (int k = 0; k < sub; k++) {
		mju_zero(d->qfrc_applied, nv);
		for (size_t p = 0; p < pushes.size();) { Push &q = pushes[p]; double t[3] = {0, 0, 0}, at[3]; mju_mulMatVec3(at, d->xmat + 9 * q.body, q.at.data()); mju_addTo3(at, d->xpos + 3 * q.body); mj_applyFT(m, d, q.f.data(), t, at, q.body, d->qfrc_applied); if ((q.left -= m->opt.timestep) <= 1e-9) pushes.erase(pushes.begin() + p); else p++; }
		mj_step(m, d);
	}
}
// least effort: min |Aa-b|^2 + e|a|^2 + s|a-prev|^2, 0<=a<=ub, by Newton's method on the small (joint-sized) dual problem
void MuscleBody::solve(const VectorXd &b, const VectorXd &prev, const VectorXd &ub, int nm, VectorXd &out) {
	int N = C.size(); VectorXd e(N), v(N), u(N); if (y.size() != n) y = VectorXd::Zero(n); MatrixXd K(n, n); double tol = 1e-6 * (1 + b.cwiseAbs().maxCoeff()); out.resize(N);
	auto At = [&](const VectorXd &z, VectorXd &r) { for (int i = 0; i < N; i++) { double s = 0; const Col &c = C[i]; for (int p = 0; p < c.k; p++) s += c.v[p] * z[c.idx[p]]; r[i] = s; } };
	for (int i = 0; i < N; i++) e[i] = i < nm ? effort + smooth : 4e-3;
	At(y, v); for (int i = 0; i < N; i++) v[i] = v[i] / e[i] + (i < nm ? smooth * prev[i] / e[i] : 0);
	for (iters = 0; iters < 80; iters++) {
		VectorXd g = y - b; K.setIdentity();
		for (int i = 0; i < N; i++) { const Col &c = C[i]; double t = clamp(v[i], 0., ub[i]); if (t) for (int p = 0; p < c.k; p++) g[c.idx[p]] += c.v[p] * t; if (v[i] > 0 && v[i] < ub[i]) for (int p = 0; p < c.k; p++) { double s = c.v[p] / e[i]; for (int q = 0; q < c.k; q++) if (c.idx[q] <= c.idx[p]) K(c.idx[p], c.idx[q]) += s * c.v[q]; } }
		if (g.cwiseAbs().maxCoeff() < tol) break;
		VectorXd dy = -K.selfadjointView<Lower>().llt().solve(g); At(dy, u); double c0 = dy.dot(y - b), c1 = dy.squaredNorm();
		auto slope = [&](double t) { double s = c0 + t * c1; for (int i = 0; i < N; i++) s += u[i] * clamp(v[i] + t * u[i] / e[i], 0., ub[i]); return s; };
		double t = 1; if (slope(1) > 0) { double l = 0, h = 1; for (int k = 0; k < 40; k++) { t = .5 * (l + h); if (slope(t) < 0) l = t; else h = t; } t = .5 * (l + h); }
		y += t * dy; for (int i = 0; i < N; i++) v[i] += t * u[i] / e[i];
	}
	for (int i = 0; i < N; i++) out[i] = clamp(v[i], 0., ub[i]);
}
