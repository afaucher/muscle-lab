#include "touch.h"
#include <algorithm>
#include <cmath>
#include <string>
using namespace std; using V3 = Touch::V3; using M3 = Touch::M3;
static double cl(double x, double a, double b) { return min(max(x, a), b); }
void Touch::init(const mjModel *m) {
	caps.clear(); pairs.clear(); auto id = [&](const string &n) { return mj_name2id(m, mjOBJ_BODY, n.c_str()); };
	auto geom = [&](const string &n, double r, double k) { int g = mj_name2id(m, mjOBJ_GEOM, n.c_str()); if (g < 0) return -1; double R[9]; mju_quat2Mat(R, m->geom_quat + 4 * g); V3 c(m->geom_pos[3 * g], m->geom_pos[3 * g + 1], m->geom_pos[3 * g + 2]), ax = V3(R[2], R[5], R[8]) * m->geom_size[3 * g + 1]; caps.push_back({m->geom_bodyid[g], c - ax, c + ax, r > 0 ? r : m->geom_size[3 * g], k, V3::Zero(), V3::Zero()}); return (int)caps.size() - 1; };
	auto ball = [&](const string &n, V3 a, V3 b_, double r, double k) { caps.push_back({id(n), a, b_, r, k, V3::Zero(), V3::Zero()}); return (int)caps.size() - 1; };
	int skull = ball("head", V3(-.02, .085, 0), V3(.015, .085, 0), .082, 9000), jaw = ball("head", V3(.055, .02, 0), V3(.045, .06, 0), .055, 9000), neck = geom("hat_cervical_coll", .055, 9000);
	int up[2], fore[2], hand[2], thigh[2]; const char *z[2] = {"_r", "_l"};
	for (int s = 0; s < 2; s++) { string q = z[s]; up[s] = geom("humerus_coll" + q, .042, 5000); fore[s] = geom("radius_coll" + q, .034, 4000); hand[s] = geom("3mcskin_coll" + q, .03, 2500); }
	int ch[3], n = 0; for (int g = 0; g < m->ngeom; g++) if (m->geom_bodyid[g] == id("torso") && m->geom_type[g] == mjGEOM_CAPSULE && n < 3) { double R[9]; mju_quat2Mat(R, m->geom_quat + 4 * g); V3 c(m->geom_pos[3 * g], m->geom_pos[3 * g + 1], m->geom_pos[3 * g + 2]), ax = V3(R[2], R[5], R[8]) * m->geom_size[3 * g + 1]; caps.push_back({m->geom_bodyid[g], c - ax, c + ax, m->geom_size[3 * g] * .92, 12000, V3::Zero(), V3::Zero()}); ch[n++] = caps.size() - 1; }
	for (int s = 0; s < 2; s++) { string q = z[s]; thigh[s] = geom("femur1_col" + q, .07, 9000); geom("femur2_col" + q, .06, 9000); geom("tibia1_col" + q, .05, 8000); geom("tibia2_col" + q, .042, 8000); geom("foot_col1" + q, .03, 5000); }
	for (int s = 0; s < 2; s++) { for (int a : {fore[s], hand[s], up[s]}) for (int b_ : {skull, jaw, neck}) pairs.push_back({a, b_}); pairs.push_back({fore[s], fore[1 - s]}); pairs.push_back({hand[s], fore[1 - s]}); pairs.push_back({hand[s], up[1 - s]}); if (s) pairs.push_back({hand[0], hand[1]}); }
	pairs.push_back({fore[0], up[1]}); pairs.push_back({fore[1], up[0]}); trunkFrom = pairs.size();
	for (int s = 0; s < 2; s++) for (int a : {fore[s], hand[s]}) { for (int i = 0; i < n; i++) pairs.push_back({a, ch[i]}); pairs.push_back({a, thigh[0]}); pairs.push_back({a, thigh[1]}); }
}
static V3 velAt(const mjModel *m, const mjData *d, int body, const V3 &p) { const mjtNum *c = d->cvel + 6 * body, *o = d->subtree_com + 3 * m->body_rootid[body]; V3 w(c[0], c[1], c[2]), v(c[3], c[4], c[5]); return v + w.cross(p - V3(o[0], o[1], o[2])); }
static void nearest(const V3 &p1, const V3 &q1, const V3 &p2, const V3 &q2, V3 &c1, V3 &c2) {
	V3 d1 = q1 - p1, d2 = q2 - p2, r = p1 - p2; double a = d1.squaredNorm() + 1e-12, e = d2.squaredNorm() + 1e-12, f = d2.dot(r), c = d1.dot(r), b = d1.dot(d2), den = a * e - b * b, s = den > 1e-12 ? cl((b * f - c * e) / den, 0, 1) : 0, t = (b * s + f) / e;
	if (t < 0) { t = 0; s = cl(-c / a, 0, 1); } else if (t > 1) { t = 1; s = cl((b - c) / a, 0, 1); } c1 = p1 + s * d1; c2 = p2 + t * d2;
}
void Touch::push(const mjModel *m, mjData *d) {
	if (caps.empty()) return; hardest = wall = 0; double zero[3] = {0, 0, 0};
	for (Cap &c : caps) { Eigen::Map<const Eigen::Matrix<double, 3, 3, Eigen::RowMajor>> R(d->xmat + 9 * c.body); Eigen::Map<const V3> x(d->xpos + 3 * c.body); c.A = x + R * c.a; c.B = x + R * c.b; }
	if (self) { int N = trunkToo ? pairs.size() : trunkFrom; for (int i = 0; i < N; i++) {
		Cap &p = caps[pairs[i].first], &q = caps[pairs[i].second]; if (p.r < 0 || q.r < 0) continue; V3 a, b; nearest(p.A, p.B, q.A, q.B, a, b); V3 g = a - b; double l = g.norm(), pen = p.r + q.r - l; if (pen <= 0 || l < 1e-6) continue;
		V3 nrm = g / l, at = .5 * (a + b), v = velAt(m, d, p.body, at) - velAt(m, d, q.body, at); double k = min(p.stiff, q.stiff), f = cl(k * pen - 45 * v.dot(nrm), 0, 400); V3 F = f * nrm, G = -F; hardest = max(hardest, f);
		mj_applyFT(m, d, F.data(), zero, at.data(), p.body, d->qfrc_applied); mj_applyFT(m, d, G.data(), zero, at.data(), q.body, d->qfrc_applied);
	} }
	V3 mid = caps[0].A; for (const Solid &s : solids) {
		if ((V3(s.at[0], s.at[1], 0) - V3(mid[0], mid[1], 0)).norm() > 2.2 + hypot(s.half[0], s.half[1])) continue;
		for (Cap &c : caps) if (c.r > 0) for (int e = 0; e < 3; e++) {
			V3 p = c.A + (c.B - c.A) * (.5 * e), q = s.R.transpose() * (p - s.at), n, h = s.half; double gap;
			if (s.round) { double rr = hypot(q[0], q[1]); V3 o(rr - h[0], abs(q[2]) - h[2], 0); if (o[0] > c.r || o[1] > c.r) continue; V3 rad = rr > 1e-6 ? V3(q[0] / rr, q[1] / rr, 0) : V3(1, 0, 0), ax(0, 0, q[2] < 0 ? -1 : 1);
				if (o[0] > 0 && o[1] > 0) { gap = hypot(o[0], o[1]); n = (rad * o[0] + ax * o[1]) / gap; } else if (o[0] > o[1]) { gap = o[0]; n = rad; } else { gap = o[1]; n = ax; } }
			else { V3 o = q.cwiseAbs() - h; if (o.maxCoeff() > c.r) continue; V3 out = o.cwiseMax(0); double l = out.norm(); if (l > 1e-9) { gap = l; n = V3(q[0] < 0 ? -out[0] : out[0], q[1] < 0 ? -out[1] : out[1], q[2] < 0 ? -out[2] : out[2]) / l; } else { int i; gap = o.maxCoeff(&i); n = V3::Zero(); n[i] = q[i] < 0 ? -1 : 1; } }
			double pen = c.r - gap; if (pen <= 0) continue; V3 w = s.R * n, v = velAt(m, d, c.body, p); double vn = v.dot(w), k = c.stiff * .7, f = cl(k * min(pen, .12) - 90 * vn, 0, 900); V3 vt = v - vn * w, F = f * w; double sl = vt.norm(); if (sl > 1e-6) F -= vt / sl * min(.6 * f, 120 * sl);
			wall = max(wall, f); mj_applyFT(m, d, F.data(), zero, p.data(), c.body, d->qfrc_applied);
		}
	}
}
