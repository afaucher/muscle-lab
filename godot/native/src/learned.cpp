#include "learned.h"
#include <cstdint>
#include <fstream>
using namespace Eigen; using RowM = Matrix<double, 3, 3, RowMajor>;
static Matrix3d rot(const mjtNum *x) { return Map<const RowM>(x); }
// The file, little-endian: "GETUP1\0\0"; ints: joints in all, led joints, muscles, limbs, inputs, two hidden sizes; then the names of the led joints and of the limbs' bodies,
// each closed by a zero; then doubles: standing pose (all joints), reach, lowest, highest, trunk and hips as they stand (3x3 each), head height, kp, kd, rest; then floats: mean, spread, three layers
bool Learned::load(const char *file, const MuscleBody &b) {
	ready = false; std::ifstream f(file, std::ios::binary); if (!f) { why = "no file"; return false; } char tag[8]; int32_t c[7]; f.read(tag, 8); f.read((char *)c, sizeof c); const mjModel *m = b.m;
	if (!f || std::string(tag, 6) != "GETUP1") { why = "not a get-up"; return false; } if (c[0] != m->nq || c[2] != m->nu || c[1] < 1 || c[1] > m->nq || c[3] < 4 || c[3] > 16 || c[4] < 1 || c[4] > 4096 || c[5] < 1 || c[5] > 4096 || c[6] < 1 || c[6] > 4096) { why = "made for another body"; return false; }
	const int J = c[1], L = c[3], I = c[4]; if (I != 3 * J + 15 + 3 * L + 4) { why = "sizes do not add up"; return false; } auto word = [&] { std::string s; std::getline(f, s, '\0'); return s; };
	led.clear(); limbs.clear(); for (int i = 0; i < J; i++) { std::string s = word(); led.push_back(mj_name2id(m, mjOBJ_JOINT, s.c_str())); if (led.back() < 0) { why = "no joint called " + s; return false; } } for (int i = 0; i < L; i++) { std::string s = word(); limbs.push_back(mj_name2id(m, mjOBJ_BODY, s.c_str())); if (limbs.back() < 0) { why = "no body called " + s; return false; } }
	auto D = [&](int k) { VectorXd v(k); f.read((char *)v.data(), 8 * k); return v; }; auto F = [&](int k) { VectorXf v(k); f.read((char *)v.data(), 4 * k); return v; };
	stand = D(m->nq); reach = D(J); lo = D(J); hi = D(J); VectorXd x = D(9), p = D(9), z = D(4); X0 = rot(x.data()); P0 = rot(p.data()); tall = z[0]; kp = z[1]; kd = z[2]; rest = z[3]; mean = F(I); dev = F(I);
	int in = I; for (int k = 0; k < 3; k++) { int out = k < 2 ? c[5 + k] : J; W[k].resize(out, in); f.read((char *)W[k].data(), 4 * out * in); B[k] = F(out); in = out; }      // a column of W is one input, as numpy writes its rows
	if (!f) { why = "the file is cut short"; return false; } if (f.peek() != EOF) { why = "the file is too long"; return false; }
	n = J; base.resize(J); for (int i = 0; i < J; i++) base[i] = stand[led[i]]; bPelvis = mj_name2id(m, mjOBJ_BODY, "pelvis"); joint.assign(m->nv, 1); for (int j = 0; j < m->njnt; j++) if (std::string(mj_id2name(m, mjOBJ_JOINT, j)).rfind("root", 0) == 0) joint[j] = 0;
	seen = VectorXf::Zero(I); begin(); return ready = true;
}
void Learned::begin() { wish = VectorXf::Zero(n); goal = stand; calm = t = 0; }
void Learned::look(const MuscleBody &b) {                                    // in the order of look() in lab/learn/card.py
	const mjData *d = b.d; int k = 0; auto put = [&](double v) { seen[k++] = (float)v; }; auto put3 = [&](const Vector3d &v) { for (int i = 0; i < 3; i++) put(v[i]); }; auto at = [&](int i) { return Vector3d(Map<const Vector3d>(d->xpos + 3 * i)); };
	Matrix3d R = rot(d->xmat + 9 * b.bTorso) * X0.transpose(), P = rot(d->xmat + 9 * bPelvis) * P0.transpose(); Vector3d chest = at(b.bTorso), com = Map<const Vector3d>(d->subtree_com), feet(0, 0, 0); for (int i = 0; i < 4; i++) feet += .25 * at(limbs[i]);
	double cz = cos(d->qpos[3]), sz = sin(d->qpos[3]), cy = cos(d->qpos[4]), sy = sin(d->qpos[4]), z = d->qvel[3], y = d->qvel[4], x = d->qvel[5]; Vector3d turning(-sz * y + cz * cy * x, cz * y + sz * cy * x, z - sy * x);
	for (int i = 0; i < n; i++) put(d->qpos[led[i]] - base[i]); for (int i = 0; i < n; i++) put(.1 * d->qvel[led[i]]);
	put3(R.row(2)); put3(P.row(2)); put3(.2 * (R.transpose() * turning)); put3(.5 * (R.transpose() * Vector3d(d->qvel[0], d->qvel[1], d->qvel[2]))); put3(2 * (R.transpose() * (com - feet)));
	for (int l : limbs) put3(R.transpose() * (at(l) - chest)); put(d->xipos[3 * b.bHead + 2]); put(com[2]); put(.5 * (at(limbs[0])[2] + at(limbs[1])[2])); put(chest[2]); for (int i = 0; i < n; i++) put(wish[i]);
}
bool Learned::standing(const MuscleBody &b) const {
	const mjData *d = b.d; Vector2d feet(0, 0); for (int i = 0; i < 4; i++) feet += .25 * Vector2d(d->xpos[3 * limbs[i]], d->xpos[3 * limbs[i] + 1]); Vector3d up = (rot(d->xmat + 9 * b.bTorso) * X0.transpose()).row(2);
	return d->xipos[3 * b.bHead + 2] > .92 * tall && up[2] > .9945 && (Vector2d(d->subtree_com[0], d->subtree_com[1]) - feet).norm() < .1 && Vector3d(d->qvel[0], d->qvel[1], d->qvel[2]).norm() < .25;
}
void Learned::tick(MuscleBody &b) {
	mjData *d = b.d; const mjModel *m = b.m; if (lround(t / b.dt) % 2 == 0) {
		look(b); VectorXf x = ((seen - mean).array() / dev.array()).cwiseMax(-6).cwiseMin(6); for (int k = 0; k < 3; k++) { x = (W[k] * x + B[k]).eval(); if (k < 2) x = x.array().tanh(); } wish = x.cwiseMax(-3).cwiseMin(3);
		goal = stand; for (int i = 0; i < n; i++) goal[led[i]] = std::min(hi[i], std::max(lo[i], base[i] + reach[i] * wish[i]));
		for (int e = 0; e < m->neq; e++) { int j = m->eq_obj1id[e], j2 = m->eq_obj2id[e]; const mjtNum *c = m->eq_data + mjNEQDATA * e; double u = j2 >= 0 ? goal[j2] - m->qpos0[j2] : 0; goal[j] = m->qpos0[j] + c[0] + u * (c[1] + u * (c[2] + u * (c[3] + u * c[4]))); }
	}
	b.grip(false); b.stun *= exp(-b.dt / .22); for (int k = 0; k < b.sub; k++) {
		for (int i = 0; i < b.nu; i++) { double e = 0, v = 0, size = 1e-4; int a = d->moment_rowadr[i]; for (int r = 0; r < d->moment_rownnz[i]; r++) { int j = d->moment_colind[a + r]; if (!joint[j]) continue; double g = d->actuator_moment[a + r]; e += g * (d->qpos[j] - goal[j]); v += g * d->qvel[j]; if (m->jnt_type[j] == mjJNT_HINGE) size += fabs(g); }
			b.a[i] = b.seized[i] > 0 ? 1 : b.health[i] * (1 - b.stun[i]) * std::min(1., std::max(0., rest + (kp * e + kd * v) / size)); d->ctrl[i] = b.a[i]; }
		b.step();
	}
	t += b.dt; calm = standing(b) ? calm + b.dt : 0;
}
