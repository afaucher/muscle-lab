#include "crawl.h"
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <map>
#include <string>
using namespace std; using namespace Eigen;
static const double D = M_PI / 180; typedef Vector3d V3_;
// How firmly each joint is held on the floor. Every joint a body has must be here, the slack ones (fingers, toes) too: one that isn't is an error, never a guess, or a new body gets limbs that hang limp and nobody notices.
static double firmness(string s) {
	static const map<string, double> FIRM = {{"elv_angle", 160}, {"shoulder_elv", 200}, {"shoulder_rot", 90}, {"elbow_flexion", 140}, {"pro_sup", 14}, {"deviation", 14}, {"flexion", 14}, {"hip_flexion", 220}, {"hip_adduction", 180}, {"hip_rotation", 60}, {"knee_angle", 160}, {"ankle_angle", 40}, {"flex_extension", 350}, {"lat_bending", 350}, {"axial_rotation", 350}, {"subtalar_angle", 3}, {"mtp_angle", 3},
		{"cmc_flexion", 3}, {"cmc_abduction", 3}, {"mp_flexion", 3}, {"ip_flexion", 3}, {"mcp2_flexion", 3}, {"mcp2_abduction", 3}, {"pm2_flexion", 3}, {"md2_flexion", 3}, {"mcp3_flexion", 3}, {"mcp3_abduction", 3}, {"pm3_flexion", 3}, {"md3_flexion", 3}, {"mcp4_flexion", 3}, {"mcp4_abduction", 3}, {"pm4_flexion", 3}, {"md4_flexion", 3}, {"mcp5_flexion", 3}, {"mcp5_abduction", 3}, {"pm5_flexion", 3}, {"md5_flexion", 3}};
	if (s.rfind("low_", 0) == 0) s = s.substr(4);                            // a second pair of arms: as firm as the first
	if (s.size() > 2 && (s.substr(s.size() - 2) == "_r" || s.substr(s.size() - 2) == "_l")) s.resize(s.size() - 2);
	auto f = FIRM.find(s); return f == FIRM.end() ? -1 : f->second;
}
Crawler::Crawler(MuscleBody &body) : b(body) {
	const char *z[2] = {"_r", "_l"}, *an[7] = {"elv_angle", "shoulder_elv", "shoulder_rot", "elbow_flexion", "pro_sup", "deviation", "flexion"}, *ln[5] = {"hip_flexion", "hip_adduction", "hip_rotation", "knee_angle", "ankle_angle"}, *sn[3] = {"flex_extension", "lat_bending", "axial_rotation"};
	for (int s = 0; s < 2; s++) { for (int i = 0; i < 7; i++) A[s][i] = b.jointIndex(string(an[i]) + z[s]); for (int i = 0; i < 5; i++) A2[s][i] = b.jointIndex(string("low_") + an[i] + z[s]); for (int i = 0; i < 5; i++) L[s][i] = b.jointIndex(string(ln[i]) + z[s]); } for (int i = 0; i < 3; i++) S[i] = b.jointIndex(sn[i]);
	kp = VectorXd::Constant(b.n, 3); for (int k = 0; k < b.n; k++) if (!b.isRoot[k]) { string s = mj_id2name(b.m, mjOBJ_JOINT, b.ind[k]); double f = firmness(s); if (f < 0) { strange.push_back(s); fprintf(stderr, "crawl.cpp: no firmness for joint %s, add it to FIRM\n", s.c_str()); } else kp[k] = f; }
}
bool Crawler::lowArms() { if (A2[0][0] < 0 || A2[1][0] < 0) return false; useLow = b.lowHands = true; return true; }
void Crawler::set(VectorXd &q, int j, double deg) { if (j < 0) return; int J = b.ind[j]; double v = deg * D; if (b.m->jnt_limited[J]) v = min(max(v, b.m->jnt_range[2 * J] + .05), b.m->jnt_range[2 * J + 1] - .05); q[j] = v; }
double Crawler::facing() const { const double *R = b.d->xmat + 9 * b.bTorso; Matrix3d T = Map<const Matrix<double, 3, 3, RowMajor>>(R) * b.torso0.transpose(); Vector3d up = T * Vector3d(0, 0, 1); return atan2(up[0], -up[1]); }
double Crawler::chestDown() const { Matrix3d T = Map<const Matrix<double, 3, 3, RowMajor>>(b.d->xmat + 9 * b.bTorso) * b.torso0.transpose(); return -(T * Vector3d(0, -1, 0))[2]; }
void Crawler::pickSide() { Matrix3d T = Map<const Matrix<double, 3, 3, RowMajor>>(b.d->xmat + 9 * b.bTorso) * b.torso0.transpose(); double lean = (T * Vector3d(1, 0, 0))[2]; rollSide = lean > 0 ? 0 : 1; }   // roll onto the shoulder that is already lower
Vector2d Crawler::head() const { return Vector2d(b.d->xpos[3 * b.bHead], b.d->xpos[3 * b.bHead + 1]); }
bool Crawler::armsBack() const { double lo = 9; for (int s = 0; s < 2; s++) if (A[s][1] >= 0) lo = min(lo, b.d->qpos[b.ind[A[s][1]]] / D); return lo < 75; }
void Crawler::sweep(Phase next) { then = next; what = SWEEP; t = 0; for (int k = 0; k < b.n; k++) from[k] = b.d->qpos[b.ind[k]]; }
Vector2d Crawler::comSpeed() const { vector<double> J(3 * b.nv); mj_jacSubtreeCom(b.m, b.d, J.data(), 0); Vector2d v(0, 0); for (int i = 0; i < 2; i++) for (int j = 0; j < b.nv; j++) v[i] += J[i * b.nv + j] * b.d->qvel[j]; return v; }
double Crawler::leanNow() const { Matrix3d T = Eigen::AngleAxisd(-b.heading, Vector3d::UnitZ()).toRotationMatrix() * Map<const Matrix<double, 3, 3, RowMajor>>(b.d->xmat + 9 * b.bTorso) * b.torso0.transpose(); double a = atan2(-T(1, 2), T(2, 2)); return a < -1 ? a + 2 * M_PI : a; }
void Crawler::sit() { b.hands = false; b.plant[0] = b.plant[1] = true; b.tall = 0; b.active = false; what = CRAWL; if (chestDown() < .35) { what = ROLL; pickSide(); } t = 0; phase = 0; for (int k = 0; k < b.n; k++) from[k] = b.d->qpos[b.ind[k]]; }   // that didn't work: back to the floor
bool Crawler::fourDown() const { for (const char *n : {"toes_r", "toes_l", "thirdmc_r", "thirdmc_l"}) if (b.d->xpos[3 * mj_name2id(b.m, mjOBJ_BODY, n) + 2] > (n[1] == 'o' ? .085 : .065)) return false; return true; }
bool Crawler::overFeet(double mg) const { double lo[2] = {9, 9}, hi[2] = {-9, -9}, a = facing(); for (int g : b.foot) if (b.m->geom_type[g] == mjGEOM_CAPSULE) for (int s = -1; s < 2; s += 2) { double x = b.d->geom_xpos[3 * g] + s * b.d->geom_xmat[9 * g + 2] * b.m->geom_size[3 * g + 1], y = b.d->geom_xpos[3 * g + 1] + s * b.d->geom_xmat[9 * g + 5] * b.m->geom_size[3 * g + 1], f = x * sin(b.heading) - y * cos(b.heading), q = x * cos(b.heading) + y * sin(b.heading); lo[0] = min(lo[0], f); hi[0] = max(hi[0], f); lo[1] = min(lo[1], q); hi[1] = max(hi[1], q); } double x = b.d->subtree_com[0], y = b.d->subtree_com[1], f = x * sin(b.heading) - y * cos(b.heading), q = x * cos(b.heading) + y * sin(b.heading); return f > lo[0] + mg && f < hi[0] - mg && q > lo[1] + mg && q < hi[1] - mg; }
bool Crawler::handBack() const { double a = facing(); Vector2d fw(sin(a), -cos(a)), c(b.d->subtree_com[0], b.d->subtree_com[1]); for (int s = 0; s < 2; s++) { int h = mj_name2id(b.m, mjOBJ_BODY, s ? "thirdmc_l" : "thirdmc_r"), k = A[s][1]; if ((b.vigour.size() <= k || b.vigour[k] > .5) && (Vector2d(b.d->xpos[3 * h], b.d->xpos[3 * h + 1]) - c).dot(fw) < .6) return true; } return false; }
bool Crawler::getUp() { swept = 0; if (learned.ready && !half && (what == ROLL || what == CRAWL || what == SHOOT)) { stood = false; learned.begin(); what = LEARNED; return true; } if (what != CRAWL && what != SHOOT) return false; stood = false; if (armsBack()) { sweep(UP); return true; } what = UP; t = -.9; for (int k = 0; k < b.n; k++) from[k] = b.d->qpos[b.ind[k]]; return true; }
bool Crawler::shoot(int s) { if (what != CRAWL && what != SHOOT) return false; if (what == CRAWL) { what = SHOOT; gunSide = s; t = 0; for (int k = 0; k < b.n; k++) from[k] = b.d->qpos[b.ind[k]]; } return true; }
bool Crawler::grab(int s) { if (what != CRAWL) return false; what = GRAB; arm = s; t = 0; nearest = 9; grabbed = false; for (int k = 0; k < b.n; k++) from[k] = b.d->qpos[b.ind[k]]; return true; }
void Crawler::goTo(double x, double y, double r) { goal = Vector2d(x, y); within = r; }
double Crawler::headingError() const { Vector2d d = goal - Vector2d(b.d->xpos[3 * b.bTorso], b.d->xpos[3 * b.bTorso + 1]); double e = atan2(d[0], -d[1]) - facing(); while (e > M_PI) e -= 2 * M_PI; while (e < -M_PI) e += 2 * M_PI; return e; }
bool Crawler::faceDown() const { Matrix3d T = Map<const Matrix<double, 3, 3, RowMajor>>(b.d->xmat + 9 * b.bTorso) * b.torso0.transpose(); return (T * Vector3d(0, -1, 0))[2] < -.5; }
void Crawler::lie(VectorXd &q) { q = b.qr; q[b.jointIndex("root_rx")] = 88 * D; q[b.jointIndex("root_z")] += -.75; for (int s = 0; s < 2; s++) { set(q, A[s][0], 60); set(q, A[s][1], 140); set(q, A[s][3], 50); set(q, L[s][4], -35); } b.full(q, b.d->qpos); mj_forward(b.m, b.d); double l = 1e9; for (int g = 0; g < b.m->ngeom; g++) if (b.m->geom_contype[g]) { double r = b.low(g); if (b.m->geom_type[g] == mjGEOM_CAPSULE || b.m->geom_type[g] == mjGEOM_ELLIPSOID || b.m->geom_type[g] == mjGEOM_SPHERE) l = min(l, b.d->geom_xpos[3 * g + 2] - r); } q[b.jointIndex("root_z")] -= l - .002; b.full(q, b.d->qpos); mju_zero(b.d->qvel, b.nv); mj_forward(b.m, b.d); }
void Crawler::start() { what = chestDown() < .35 ? ROLL : CRAWL; rolls = 0; if (what == ROLL) pickSide(); phase = 0; t = 0; from.resize(b.n); for (int k = 0; k < b.n; k++) from[k] = b.d->qpos[b.ind[k]]; b.y.resize(0); }
void Crawler::tick() {
	if (what == LEARNED) {
		learned.tick(b); if (learned.calm > calmFor) { b.adopt(); stood = true; what = OFF; } else if (learned.t > learnedMost) { what = CRAWL; start(); }      // it did not manage: back to the floor, to try again later
		return;
	}
	int way_ = half && knowsHalf ? 2 : only >= 0 ? 1 : 0; if (way_ != usingWay) { if (usingWay == 0) both = g; g = way_ == 2 ? halfCrawl : way_ == 1 ? oneArm : both; usingWay = way_; usingOne = way_ == 1; }   // the crawl for two arms goes round in circles on one
	const double apart = way_ == 2 ? halfApart : .5; const RollGait &r = way_ == 2 ? halfRoll : legs < .3 ? limpRoll : this->r;
	mj_forward(b.m, b.d);
	flipped = chestDown() < -.1 ? flipped + b.dt : 0; if ((what == CRAWL || what == SHOOT || what == SWEEP) && flipped > .35) { what = ROLL; t = 0; rolls = 0; pickSide(); tips++; for (int k = 0; k < b.n; k++) from[k] = b.d->qpos[b.ind[k]]; }   // tipped onto its back again
	if (what == CRAWL && t > 4) tips = 0;
	if (what == ROLL) {
		if (t == 0 && tips % 4 >= 2 && only < 0) rollSide ^= 1;                              // the same thing again would end the same way: the other shoulder, and other ways of bringing the arms round
		sweepSlow = vary ? (tips % 2 && only < 0 ? 99 : 1) : sweepSlow;
		if (chestDown() > .75) { if (sweepSlow < 90 && armsBack()) sweep(CRAWL); else { what = CRAWL; t = 0; phase = 0; for (int k = 0; k < b.n; k++) from[k] = b.d->qpos[b.ind[k]]; } }
		else {
			t += b.dt; if (t > r.t0 + r.t1 + .5) { t = 0; rolls++; pickSide(); if (rolls % 3 == 2) rollSide ^= 1; for (int k = 0; k < b.n; k++) from[k] = b.d->qpos[b.ind[k]]; }
			VectorXd q = b.qr; int i = t > r.t0; double x = min(1., i ? (t - r.t0) / r.t1 : t / r.t0); x = x * x * (3 - 2 * x); auto K = [&](int c) { return i ? (1 - x) * r.a[0][c] + x * r.a[1][c] : r.a[0][c]; }; int n = rollSide, f = 1 - n; double sg = n ? -1 : 1;
			for (int c = 0; c < 4; c++) { set(q, A[n][c], K(c)); set(q, A[f][c], K(4 + c)); } set(q, S[0], K(8)); set(q, S[1], sg * K(9)); set(q, S[2], sg * K(10)); int li[3] = {0, 1, 3}; for (int c = 0; c < 3; c++) { set(q, L[n][li[c]], K(11 + c)); set(q, L[f][li[c]], K(14 + c)); }
			if (!i) q = (1 - x) * from + x * q; follow(q, r.k); b.drive(); return;
		}
	}
 VectorXd q = b.qr; double u = min(1., t / .8); u = u * u * (3 - 2 * u); if (u >= 1) phase += b.dt / g.beat; t += b.dt;
	auto wave = [&](double at) { return sin(2 * M_PI * (phase - at)); };
	if (what == SWEEP) {
		double sweepSlow = then == UP ? up.slow : this->sweepSlow, sweepFirm = then == UP ? up.firm : this->sweepFirm;
		static const double K[3][4] = {{5, 95, 0, 95}, {5, 95, 0, 95}, {50, 135, 0, 55}}; double at[4] = {0, .4 * sweepSlow, .8 * sweepSlow, 1.2 * sweepSlow}; int i = 0; while (i < 2 && t >= at[i + 1]) i++; double x = min(1., (t - at[i]) / (at[i + 1] - at[i])); x = x * x * (3 - 2 * x); VectorXd q = b.qr; t += b.dt;
		for (int s = 0; s < 2; s++) { bool back = from[A[s][1]] / D < 75; for (int c = 0; c < 4; c++) { double a0 = i ? K[i - 1][c] : from[A[s][c]] / D; set(q, A[s][c], back ? (1 - x) * a0 + x * K[i][c] : K[2][c]); } set(q, A[s][4], 60); if (useLow) { const double by[5] = {lowBy[0], lowBy[1], 0, lowBy[2], 80}; for (int c = 0; c < 5; c++) set(q, A2[s][c], by[c]); } set(q, L[s][0], 0); set(q, L[s][1], -sweepWide); set(q, L[s][3], 8); set(q, L[s][4], -30); }
		set(q, S[0], -14); double l = from[A[0][1]], r_ = from[A[1][1]]; set(q, S[1], (l < r_ ? -1 : 1) * 10); if (sweepTurn) { Matrix3d T_ = Map<const Matrix<double, 3, 3, RowMajor>>(b.d->xmat + 9 * b.bTorso) * b.torso0.transpose(); double lean = (T_ * Vector3d(1, 0, 0))[2]; set(q, S[2], sweepTurn * min(1., max(-1., lean * 2))); } if (t < .3) q = (1 - t / .3) * from + t / .3 * q; follow(q, sweepFirm); b.drive();
		if (t >= 1.2 * sweepSlow) { what = CRAWL; t = 0; phase = 0; for (int k = 0; k < b.n; k++) from[k] = b.d->qpos[b.ind[k]]; if (then == UP) { what = UP; t = -.9; } } return;
	}
	if (what == UP) {
		if (t < 0) { double x = min(1., (t + .9) / .5); x = x * x * (3 - 2 * x); VectorXd q = b.qr; static const double rest[5] = {60, 140, 0, 50, 60}; for (int s = 0; s < 2; s++) { for (int c = 0; c < 5; c++) { set(q, A[s][c], rest[c]); if (useLow) set(q, A2[s][c], low.a[0][c]); } set(q, L[s][0], 0); set(q, L[s][1], -8); set(q, L[s][3], 5); set(q, L[s][4], -30); } q = (1 - x) * from + x * q; 
			follow(q, 1.2); b.drive(); t += b.dt; if (t >= 0) {
			if (armsWait > 0 && handBack() && swept < armsWait) { swept++; sweep(UP); return; } swept = 0;                    // an arm still back by its hip: round to the front with it first, or there is only one to push with
			 t = 0; for (int k = 0; k < b.n; k++) from[k] = b.d->qpos[b.ind[k]]; } return; }   // lie still first, so every try starts alike
		double at = 0; int i = 0; while (i < 3 && t >= at + up.t[i]) at += up.t[i++]; double x = min(1., (t - at) / up.t[i]); x = x * x * (3 - 2 * x); VectorXd q = b.qr, p(10); static const int al[5] = {0, 1, 2, 3, 4};
		auto put = [&](VectorXd &z, const double *v) { for (int s = 0; s < 2; s++) { for (int c = 0; c < 5; c++) set(z, A[s][al[c]], v[c]); set(z, L[s][0], v[6]); set(z, L[s][3], v[7]); set(z, L[s][4], v[8]); set(z, L[s][1], -v[9]); if (useLow) for (int c = 0; c < 5; c++) set(z, A2[s][c], low.a[min(3, max(0, int((v - up.a[0]) / 10)))][c]); } set(z, S[0], v[5]); };
		put(q, up.a[i]); if (i) { VectorXd w = b.qr; put(w, up.a[i - 1]); q = (1 - x) * w + x * q; } else q = (1 - x) * from + x * q;
		if (i) { double a = facing(), on = i > 1 ? 1 : x; Vector2d fw(sin(a), -cos(a)), si(-cos(a), -sin(a)), v = comSpeed(), o(b.d->subtree_com[0], b.d->subtree_com[1]); for (int s = 0; s < 2; s++) o -= .5 * Vector2d(b.d->xpos[3 * b.bCal[s]], b.d->xpos[3 * b.bCal[s] + 1]);   // where its weight is against its feet, and where it is going: lean and shift against it
			auto cl = [](double z, double m) { return min(m, max(-m, z)); }; double e = cl(o.dot(si), .3), ev = cl(v.dot(si), 1.2), f = cl(o.dot(fw), .6), fv = cl(v.dot(fw), 1.5), ab = on * (up.sideAbd[0] * e + up.sideAbd[1] * ev), be = on * (up.sideBend[0] * e + up.sideBend[1] * ev), hi = on * (up.fwdHip[0] * f + up.fwdHip[1] * fv), an = on * (up.fwdAnkle[0] * f + up.fwdAnkle[1] * fv);
			for (int s = 0; s < 2; s++) { set(q, L[s][1], q[L[s][1]] / D + (s ? -ab : ab)); set(q, L[s][0], q[L[s][0]] / D + hi); set(q, L[s][4], q[L[s][4]] / D + an); } set(q, S[1], q[S[1]] / D + be); }
		double kl = g.kLeg; g.kLeg = up.kLeg; follow(q, up.k); g.kLeg = kl; b.drive(); t += b.dt;
		if (useFold && foldWay.size() && t > up.t[0] + up.t[1] + foldFrom * up.t[2] && b.d->subtree_com[2] > .27 && fourDown()) { startKneel(true); return; }
		if (useKneel && kneeWay.size() && t > up.t[0] + up.t[1] && b.d->subtree_com[2] > .2) { startKneel(); return; }
		double full = up.t[0] + up.t[1] + up.t[2] + up.t[3]; bool now_ = false; if (up.riseAt > -1 && t > up.t[0] + up.t[1] && b.d->subtree_com[2] > .58) {     // up on its feet with its weight swinging back over them: go now, before it is past its heels
			double a = facing(), fl = max(b.d->xpos[3 * b.bCal[0] + 2], b.d->xpos[3 * b.bCal[1] + 2]) - b.flatZ; Vector2d fw(sin(a), -cos(a)), c = .5 * Vector2d(b.d->xpos[3 * b.bCal[0]] + b.d->xpos[3 * b.bCal[1]], b.d->xpos[3 * b.bCal[0] + 1] + b.d->xpos[3 * b.bCal[1] + 1]) + .15 * fw, com_(b.d->subtree_com[0], b.d->subtree_com[1]); double x_ = (com_ - c).dot(fw), v_ = comSpeed().dot(fw); now_ = fl < .07 && v_ < 0 && x_ + .26 * v_ < up.riseAt;  }
		if ((t > full || now_) && (!useBear || !early || (overFeet(.03) && comSpeed().norm() < .5))) { knee0 = min(2., .5 * (b.d->qpos[b.ind[L[0][3]]] + b.d->qpos[b.ind[L[1][3]]])); b.adopt(); pitch0 = leanNow(); h0 = b.d->subtree_com[2]; what = RISE; t = 0; calmRise = false; }
		else if (useBear && t > up.t[0] + up.t[1] && ((b.d->subtree_com[2] > .27 && fourDown()) || (early && t > full && b.d->subtree_com[2] > .2))) { b.adopt(); b.bear(); what = BEAR; t = calm = 0; for (int k = 0; k < b.n; k++) from[k] = b.d->qpos[b.ind[k]]; bearQ = b.squat(bearKnee, squatP, squatH); h0 = b.d->subtree_com[2]; pitch0 = leanNow(); up2 = 0; stepFoot = stepHand = -1; handStepAt = 0; handTurn = false; shift = false; stepAt = 0; inSteps = 0; bearFold = b.qr; put(bearFold, up.a[3]); for (int s = 0; s < 2; s++) set(bearFold, L[s][3], foldKnee); } else if (useBear && early && t > full) sit(); return;
	}
	if (what == KNEEL) { t -= b.dt; tickKneel(); return; }
	if (what == BEAR) {
// hands too far out to get its weight back? then the feet come in, one after the other, while it leans on the hands
		Vector2d mid = .5 * (b.centre(0) + b.centre(1)), fw_(sin(b.heading), -cos(b.heading)), hm(.5 * (b.handP[0] + b.handP[1]).head<2>()), com_(b.d->subtree_com[0], b.d->subtree_com[1]); double ahead = (com_ - mid).dot(fw_), apart = (b.centre(0) - b.centre(1)).norm(); Vector2d si_(-cos(b.heading), -sin(b.heading));
		bool need = (ahead > .07 && (hm - mid).dot(fw_) > handsNear) || apart > .5; if (stepFoot < 0 && !shift && need && stepHand < 0 && !(useLow && handTurn) && inSteps < bearSteps && t - stepAt > bearRest && t > .25) { double f0 = b.centre(0).dot(fw_), f1 = b.centre(1).dot(fw_); lastFoot = fabs(f0 - f1) > .1 ? (f0 < f1 ? 0 : 1) : 1 - lastFoot; shift = true; stepAt = t; }
		if (shift && stepFoot < 0 && !need) shift = false; if (need && inSteps >= bearSteps) handTurn = true;
		if (stepFoot < 0 && !shift) b.support.head<2>() = mid;
		else {   // three legs of a table: the other foot and both hands. The weight goes there first, then the foot lifts
			int k = lastFoot; Vector2d o = b.centre(1 - k), rest = o + stepLean * (hm - o); b.support.head<2>() = rest;
			if (stepFoot < 0) { if (((com_ - rest).norm() < .09 && comSpeed().norm() < .25) || t - stepAt > .9) { stepFoot = k; shift = false; stepAt = t; inSteps++; b.plant[k] = false; stepFrom = Map<V3_>(b.d->xpos + 3 * b.bCal[k]); double go = min(.27, max(0., min((com_ - b.centre(k)).dot(fw_) + .02, (hm - b.centre(k)).dot(fw_) - bearClose))), side = (hm - b.centre(k)).dot(si_) - (k ? -.15 : .15); stepTo = b.feetP[k]; stepTo.head<2>() += fw_ * go + si_ * min(.28, max(-.28, side)); } }
			else {
				double T = bearStep, u = min(1., (t - stepAt) / T), w = u * u * (3 - 2 * u), dw = 6 * u * (1 - u) / T; for (int i = 0; i < 2; i++) { b.sr[i] = stepFrom[i] + w * (stepTo[i] - stepFrom[i]); b.sv[i] = dw * (stepTo[i] - stepFrom[i]); b.sa[i] = 0; } b.sr[2] = stepFrom[2] + w * (b.feetP[k][2] - stepFrom[2]) + .06 * 4 * u * (1 - u); b.sv[2] = .06 * 4 * (1 - 2 * u) / T; b.sa[2] = 0;
				if (u >= 1) { b.plant[k] = true; V3_ q = Map<V3_>(b.d->xpos + 3 * b.bCal[k]); b.feetP[k].head<2>() = q.head<2>(); stepFoot = -1; stepAt = t; handTurn = true; }
			}
		}
		if (useLow) {                                                           // feet in, but its weight still out over its hands: with four of them it walks the furthest one back, then the next, and pushes itself back with the rest
			if (stepHand < 0 && (!need || handTurn) && stepFoot < 0 && !shift && ahead > .03 && t - handStepAt > handPause) { const double least = need ? max(handsIn, ahead + handLead) : handsIn; int far = -1; double most = least + .03; for (int s = 0; s < b.nHands(); s++) { double f = (Vector2d(b.d->xpos[3 * b.bHandB[s]], b.d->xpos[3 * b.bHandB[s] + 1]) - mid).dot(fw_); if (f > most) { most = f; far = s; } }
				if (far >= 0) { stepHand = far; handStepAt = t; handFrom = Map<V3_>(b.d->xpos + 3 * b.bHandB[far]); handGo = handFrom; handGo.head<2>() -= fw_ * min(handStride, most - least); handGo[2] = min(handFrom[2], .05); b.handFree[far] = true; } else handTurn = false; }
			else if (stepHand >= 0) { double u = min(1., (t - handStepAt) / handSwing), w = u * u * (3 - 2 * u); b.handP[stepHand] = handFrom + w * (handGo - handFrom); b.handP[stepHand][2] += .07 * 4 * u * (1 - u); if (u >= 1) { b.handFree[stepHand] = false; stepHand = -1; handStepAt = t; handTurn = false; } }
		}
		// first the hips go up and back, folded, hands following; once its weight is over its feet the trunk comes up into a squat
		double x = 0, fold = min(1., t / .8);
		{ Vector2d c = .5 * (b.centre(0) + b.centre(1)), fw(sin(b.heading), -cos(b.heading)); for (int s = 0; s < b.nHands(); s++) { Vector2d h = b.handP[s].head<2>() - c; double f = h.dot(fw); if (!b.handFree[s] && f > bearReach) b.handP[s].head<2>() -= fw * min(.4 * b.dt, f - bearReach); } }
		b.tall = (1 - x) * (h0 + fold * (foldH - h0)) + x * squatH; b.pitch = (1 - x) * (pitch0 + fold * (foldLean - pitch0)) + x * squatP; b.handHold = 1 - x; for (int s = 0; s < 2; s++) for (int i = 0; i < 7; i++) if (A[s][i] >= 0) b.hold[A[s][i]] = .05 + .95 * x; if (useLow) for (int s = 0; s < 2; s++) for (int i = 0; i < 5; i++) if (A2[s][i] >= 0) b.hold[A2[s][i]] = .05 + .95 * x;
		b.tick((1 - x) * bearFold + x * bearQ, 0); Vector2d v = comSpeed(); calm = stepFoot < 0 && stepHand < 0 && !shift && apart < .56 && ahead < .045 && fabs((com_ - mid).dot(si_)) < .06 && overFeet(.03) && v.norm() < bearV ? calm + b.dt : 0;
		if (t > bearMost && calm <= .06) { sit(); return; }
		if (calm > .06) { b.plant[0] = b.plant[1] = true; pitch0 = leanNow(); h0 = b.d->subtree_com[2]; b.hands = false; calmRise = calm > .06; knee0 = min(2., .5 * (b.d->qpos[b.ind[L[0][3]]] + b.d->qpos[b.ind[L[1][3]]])); b.adopt(); what = RISE; t = 0; }
		else if (b.d->subtree_com[2] < .27) sit();
		return;
	}
	if (what == RISE) {
		if (calmRise) t -= b.dt;   // unhurried
		if (up.riseWait > 0 && t < up.rise) {                                       // not while its weight is going past its heels: opening the hips would only throw it further back
			Vector2d fw(sin(b.heading), -cos(b.heading)), c = .5 * (b.footCentre(0) + b.footCentre(1)); double xc = (Vector2d(b.d->subtree_com[0], b.d->subtree_com[1]) - c).dot(fw) + .28 * comSpeed().dot(fw), r = min(1., max(0., (xc + up.riseWait + .04) / .04)); t -= b.dt * (1 - r); }
		double x = min(1., t / up.rise); x = x * x * (3 - 2 * x); double p, h, kn = max(.08, knee0 * (1 - x)); VectorXd q = b.squat(kn, p, h); b.pitch = p * min(1., kn / .5) + up.lean * (1 - x); if (!calmRise && unfold > 0) { double y = min(1., t / unfold); y = y * y * (3 - 2 * y); b.pitch = (1 - y) * pitch0 + y * b.pitch; h = (1 - y) * h0 + y * h; }   // from the shape it is really in, not all at once
		if (calmRise) { double y = min(1., t / bearTime); y = y * y * (3 - 2 * y); b.pitch = (1 - y) * pitch0 + y * p * min(1., kn / .5); h = (1 - y) * h0 + y * h; } b.tall = x >= 1 ? 0 : h; b.autostep = t > up.rise * (calmRise ? .9 : up.noStep); b.tick(x >= 1 ? b.qr : q, 0); b.autostep = true; t += b.dt; double head_ = b.d->xpos[3 * b.bHead + 2];
		if (t > .4 && head_ < .45) { b.pitch = b.tall = 0; b.active = false; what = CRAWL; if (chestDown() < .35) { what = ROLL; pickSide(); } t = 0; phase = 0; for (int k = 0; k < b.n; k++) from[k] = b.d->qpos[b.ind[k]]; return; }   // didn't make it
		if (x >= 1 && head_ > 1.3 && t > up.rise + .3) { b.pitch = b.tall = 0; stood = true; what = OFF; } return;
	}
	if (what == SHOOT) {
		static const double prop[4] = {80, 75, 40, 100}; double x = min(1., t / .6); x = x * x * (3 - 2 * x); t += b.dt; VectorXd q = b.qr; for (int s = 0; s < 2; s++) { if (s != gunSide) { for (int c = 0; c < 4; c++) set(q, A[s][c], prop[c]); set(q, A[s][4], g.palm); } else if (gunArm.size() == 7) for (int c = 0; c < 7; c++) set(q, A[s][c], gunArm[c] / D); set(q, L[s][1], -g.spread - 8); set(q, L[s][3], g.knee); set(q, L[s][4], -30); }
		set(q, S[0], g.arch - 6); set(q, S[1], 0); set(q, S[2], 0); q = (1 - x) * from + x * q; follow(q, 1.6); b.drive(); return;
	}
	if (what == GRAB) {                                                     // arm back, then out; the other arm props it up
		static const double back[4] = {40, 95, 0, 100}, out[4] = {60, 179, 0, 4}, prop[4] = {80, 75, 40, 100};
		if (t == 0) {                                                       // which way, from the shoulder: straight ahead, or round to its own side
			int sh = mj_name2id(b.m, mjOBJ_BODY, arm ? "humerus_l" : "humerus_r"); Vector2d w = atSpot ? reachFor : goal, v = w - Vector2d(b.d->xpos[3 * sh], b.d->xpos[3 * sh + 1]); double e = atan2(v[0], -v[1]) - facing(); while (e > M_PI) e -= 2 * M_PI; while (e < -M_PI) e += 2 * M_PI;
			aside = min(100., max(0., (arm ? 1 : -1) * e / D)); far_ = v.norm(); }
		double to[4] = {out[0] - .6 * aside, out[1] - aside, out[2], out[3] + 60 * min(1., max(0., (.55 - far_) / .35))}; double x = t < .3 ? t / .3 : 1, y = t < .3 ? 0 : min(1., (t - .3) / .28); x = x * x * (3 - 2 * x); t += b.dt; VectorXd q = b.qr;
		for (int s = 0; s < 2; s++) { for (int c = 0; c < 4; c++) set(q, A[s][c], s == arm ? (1 - y) * back[c] + y * to[c] : prop[c]); set(q, A[s][4], g.palm); set(q, L[s][1], -g.spread); set(q, L[s][3], g.knee); set(q, L[s][4], -30); }
		if (grabArm.size() == 7) for (int c = 0; c < 4; c++) set(q, A[arm][c], (1 - y) * back[c] + y * grabArm[c] / D);     // to where it really is
		set(q, S[0], g.arch); set(q, S[1], (arm ? -1 : 1) * -10. * y); set(q, S[2], (arm ? -1 : 1) * 12. * y); q = (1 - x) * from + x * q;
		if (hang && grabbed) for (int f = 2; f < 6; f++) for (const char *k : {"mcp", "pm"}) { char nm[24]; snprintf(nm, 24, "%s%d_flexion%s", k, f, arm ? "_l" : (f == 4 && *k == 'p') ? "" : "_r"); set(q, b.jointIndex(nm), *k == 'm' ? 60 : 78); }   // fingers shut
		follow(q, 1 + y); b.drive();
		int h = mj_name2id(b.m, mjOBJ_BODY, arm ? "midph3_l" : "midph3_r"); double L = hypot(b.d->xpos[3 * h] - (atSpot ? reachFor : goal)[0], b.d->xpos[3 * h + 1] - (atSpot ? reachFor : goal)[1]); if (t > .3) nearest = min(nearest, L); if (nearest < (atSpot ? .2 : .27)) grabbed = true;
		if (hang && grabbed) { t = min(t, 1.05); return; }                          // keeps hold: the arm stays out, whoever it holds drags it along
		if (t > (grabArm.size() == 7 ? 1.4 : 1.1)) { what = CRAWL; t = 0; phase = arm ? .6 : .1; for (int k = 0; k < b.n; k++) from[k] = b.d->qpos[b.ind[k]]; } return;
	}
	double er = steer ? headingError() / D : 0; if (fabs(er) > 100) { if (!turnWay) turnWay = er < 0 ? -1 : 1; er = turnWay * fabs(er); } else if (fabs(er) < 70 || er * turnWay > 0) turnWay = 0;     // you are behind it: pick a side and keep turning that way
	double tu = min(1., max(0., fabs(er) - 7) / g.turnFull) * (er < 0 ? -1 : 1) * min(1., max(0., (chestDown() - .35) / .4));   // no hard turns while it is tipping                      // + is to its left
	for (int s = 0; s < 2; s++) {
		double p = phase + (s ? apart : 0); p -= floor(p); static const double at[5] = {0, .2, .62, .82, 1}; int i = 0; while (i < 3 && p >= at[i + 1]) i++; double x = (p - at[i]) / (at[i + 1] - at[i]); x = x * x * (3 - 2 * x);
		{ double in = max(0., s ? tu : -tu) * (only == s ? oneHold : 1.), out = max(0., s ? -tu : tu); for (int c = 0; c < 4; c++) set(q, A[s][c], (1 - in) * ((1 - x) * g.arm[i][c] + x * g.arm[(i + 1) % 4][c] + (c ? 0 : out * g.wide)) + in * g.hold[c]); } set(q, A[s][4], g.palm); set(q, A[s][5], 0); set(q, A[s][6], 0);
		if (lowOwn && way_ == 0 && A2[s][0] >= 0) {
			double o = phase - lowCrawl.lag + (s ? apart : 0); o -= floor(o); int k = 0; while (k < 3 && o >= at[k + 1]) k++; double y = (o - at[k]) / (at[k + 1] - at[k]), in = max(0., s ? tu : -tu), out = max(0., s ? -tu : tu); y = y * y * (3 - 2 * y);
			for (int c = 0; c < 4; c++) { auto P = [&](int n) { return g.arm[n][c] + lowCrawl.by[n][c]; }; set(q, A2[s][c], (1 - in) * ((1 - y) * P(k) + y * P((k + 1) % 4) + (c ? 0 : out * g.wide)) + in * g.hold[c]); } set(q, A2[s][4], g.palm);
		}
		double w = wave(g.legAt + (s ? .5 : 0)); set(q, L[s][0], g.hip + g.hipSwing * max(0., w)); set(q, L[s][1], -g.spread - .5 * g.hipSwing * max(0., w)); set(q, L[s][3], g.knee + g.kneeSwing * w); set(q, L[s][4], -30);
	}
	set(q, S[0], g.arch); set(q, S[1], g.sway * wave(g.swayAt) + tu * g.turnBend * (only >= 0 ? oneBend : 1.) + (only >= 0 ? (only ? 1. : -1.) * oneLean : 0.)); set(q, S[2], g.twist * wave(g.twistAt) + tu * g.turnTwist);
	if (u < 1) q = (1 - u) * from + u * q;
	follow(q); b.drive();
}
// Where a second pair of arms goes on the floor, for every movement that says nothing of its own about them. Left alone they would be held firmly where a standing body has them, which is under it.
void Crawler::lowToo(VectorXd &q) const {
	if (A2[0][0] < 0 || A2[1][0] < 0 || (lowOwn && what == CRAWL && usingWay == 0) || (useLow && what != CRAWL && what != ROLL && what != SHOOT && what != GRAB)) return;
	const int prop = what == SHOOT ? 1 - gunSide : what == GRAB ? 1 - arm : -1;
	for (int s = 0; s < 2; s++) for (int c = 0; c < 5; c++) if (A2[s][c] >= 0) { int as = prop >= 0 ? prop : s; if (A[as][c] >= 0) const_cast<Crawler *>(this)->set(q, A2[s][c], q[A[as][c]] / D); }   // as the arm above it does: crawling, 20 of 24 falls reach you, 13 with these arms limp and 1 with them held as if standing
}
void Crawler::follow(const VectorXd &pose, double effort) {
	VectorXd qt = pose; lowToo(qt);
	MuscleBody &m = b; int n = m.n, nv = m.nv; VectorXd tmp(nv), qi(n), vi(n), need = VectorXd::Zero(n), w(n); for (int k = 0; k < n; k++) { qi[k] = m.d->qpos[m.ind[k]]; vi[k] = m.d->qvel[m.ind[k]]; } m.full(qi, tmp.data());
	mju_copy(m.x->qpos, m.d->qpos, m.m->nq); mju_zero(m.x->qvel, nv); mju_zero(m.x->act, m.m->na); mj_forward(m.m, m.x); VectorXd f0 = Map<VectorXd>(m.x->actuator_force, m.nu); mju_fill(m.x->act, 1, m.m->na); mj_fwdActuation(m.m, m.x);
	for (int j = 0; j < nv; j++) if (m.col[j] >= 0) need[m.col[j]] -= m.gv[j] * m.x->qfrc_passive[j];
	for (int k = 0; k < n; k++) { bool arm = false, leg = false, back = false; for (int s = 0; s < 2; s++) { for (int i = 0; i < 7; i++) arm |= A[s][i] == k; for (int i = 0; i < 5; i++) arm |= A2[s][i] == k; for (int i = 0; i < 5; i++) leg |= L[s][i] == k; } for (int i = 0; i < 3; i++) back |= S[i] == k; double K = kp[k] * effort * (arm ? g.kArm : leg ? g.kLeg : back ? g.kBack : 1); double e = min(.6, max(-.6, qt[k] - qi[k])); need[k] += K * e - .06 * g.damp * K * vi[k]; if (m.isRoot[k]) need[k] = 0; w[k] = m.isRoot[k] ? 0 : 1 / sqrt(kp[k]) * .6; }
	m.C.resize(m.nu); for (int i = 0; i < m.nu; i++) {
		MuscleBody::Col &c = m.C[i]; c.k = 0; double f = m.x->actuator_force[i] - f0[i]; int ad = m.d->moment_rowadr[i];
		for (int r = 0; r < m.d->moment_rownnz[i]; r++) { int j = m.d->moment_colind[ad + r], q = m.col[j]; double v = m.d->actuator_moment[ad + r] * m.gv[j]; if (q < 0 || !v || m.isRoot[q]) continue; int p = 0; while (p < c.k && c.idx[p] != q) p++; if (p == c.k) { if (c.k == 64) continue; c.idx[c.k] = q; c.v[c.k++] = 0; } c.v[p] += v; }
		for (int p = 0; p < c.k; p++) { need[c.idx[p]] -= c.v[p] * f0[i]; if (m.seized[i] > 0) need[c.idx[p]] -= c.v[p] * f; c.v[p] *= m.seized[i] > 0 ? 0 : f * w[c.idx[p]]; }
	}
	VectorXd prev = Map<VectorXd>(m.d->act, m.nu), ub(m.nu), out; for (int i = 0; i < m.nu; i++) ub[i] = m.seized[i] > 0 ? 0 : m.health[i] * (1 - m.stun[i]);
	m.solve(need.cwiseProduct(w), prev, ub, m.nu, out); m.a = out; for (int i = 0; i < m.nu; i++) { if (m.seized[i] > 0) m.a[i] = 1; double tau = m.a[i] > m.d->act[i] ? .015 : .05; m.d->ctrl[i] = min(1., max(0., m.d->act[i] + (m.a[i] - m.d->act[i]) * max(tau / m.dt, 1.))); }
}

// ---- up by way of one knee
bool Crawler::onFeet(double near_) const { const double *c = b.d->subtree_com; if (c[2] < .45) return false; Vector2d m(0, 0); for (int s = 0; s < 2; s++) { if (b.d->xpos[3 * b.bCal[s] + 2] - b.flatZ > .05) return false; Vector2d q = b.footCentre(s); m += .5 * q; } return (Vector2d(c[0], c[1]) - m).norm() < near_; }
bool Crawler::learnWay(const char *file, bool fold) { FILE *f = fopen(file, "r"); if (!f) return false; way.clear(); std::vector<double> r; double x; int c; while (fscanf(f, "%lf", &x) == 1) { r.push_back(x); c = fgetc(f); if (c == '\n' || c == '\r') { way.push_back(r); r.clear(); } } fclose(f); if (way.size() < 10 || (int)way[0].size() != b.n + 19) { way.clear(); return false; } (fold ? foldWay : kneeWay) = way; return true; }
// parts: 0,1 toes 2,3 heel 4,5 shin 6,7 hand 8,9 forearm; even right, odd left. Each stage: until which row, what is in the air, and what its weight goes over
struct Stage { double until; int off[10]; double on[10]; };
static const Stage KN[] = {
	{12, {0, 0, 0, 0, 0, 0, 0, 0, 0, 0}, {.22, .22, 0, 0, .78, .78, 0, 0, 0, 0}},             // all fours: the weight comes back onto its knees, hands sliding with it
	{36, {0, 0, 0, 0, 0, 0, 1, 1, 1, 1}, {.22, .22, 0, 0, .78, .78, 0, 0, 0, 0}},             // hands off, up tall
	{48, {0, 0, 0, 0, 0, 0, 1, 1, 1, 1}, {.2, 0, 0, 0, .8, -1, 0, 0, 0, 0}},                // over to the knee that stays
	{58, {0, 1, 0, 1, 0, 1, 1, 1, 1, 1}, {.2, 0, 0, 0, .8, -1, 0, 0, 0, 0}},                   // the other foot comes forward and is put down
	{62, {0, 0, 0, 0, 0, 1, 1, 1, 1, 1}, {.1, .1, 0, .2, .6, 0, 0, 0, 0, 0}},                 // both take some
	{999, {0, 0, 0, 0, 1, 1, 1, 1, 1, 1}, {.2, .4, 0, .4, 0, 0, 0, 0, 0, 0}}};                // over the front foot, and up
// from hands and feet, folded over: the weight comes back over the feet, hands leave, and it unfolds
static const Stage FOLD[] = {
	{16, {0, 0, 0, 0, 0, 0, 0, 0, 0, 0}, {1, 1, 0, 0, 0, 0, .25, .25, 0, 0}},                 // hips up, hands pushing it back
	{30, {0, 0, 0, 0, 0, 0, 0, 0, 0, 0}, {.8, .8, .2, .2, 0, 0, 0, 0, 0, 0}},                 // the weight comes over the feet, heels down
	{999, {0, 0, 0, 0, 0, 0, 1, 1, 1, 1}, {.5, .5, .5, .5, 0, 0, 0, 0, 0, 0}}};               // hands off, and it unfolds
static const int THROUGH = 3;
void Crawler::startKneel(bool fold) {
	folded = fold; way = fold ? foldWay : kneeWay; row = kneel.first;
	if (folded) { double least = 1e9; for (int i = 0; i < 40 && i < (int)way.size(); i++) { double e = 0; for (int s = 0; s < 2; s++) for (int j : {0, 3, 4}) e += pow(way[i][L[s][j]] - b.d->qpos[b.ind[L[s][j]]], 2); e += 2 * pow(way[i][S[0]] - b.d->qpos[b.ind[S[0]]], 2) + 9 * pow(way[i][b.n + 18] - b.d->subtree_com[2], 2); double z = way[i][b.n + 15 + 1], n_ = b.d->xmat[9 * b.bTorso + 7]; e += 2 * pow(z - n_, 2); if (e < least) { least = e; row = i; } } }   // whichever drawing it is nearest to
	if (partOf.empty()) { partOf.assign(b.m->nbody, -1); const char *z[2] = {"_r", "_l"}; for (int s = 0; s < 2; s++) { auto B = [&](const char *n) { return mj_name2id(b.m, mjOBJ_BODY, (string(n) + z[s]).c_str()); }; partOf[B("toes")] = s; partOf[B("calcn")] = 2 + s; partOf[B("tibia")] = 4 + s; for (int i = B("lunate"); i <= B("distph5"); i++) partOf[i] = 6 + s; partOf[B("ulna")] = partOf[B("radius")] = 8 + s; } }
	if (!folded) { VectorXd q(b.n); for (int k = 0; k < b.n; k++) q[k] = way[(int)KN[THROUGH].until][k]; b.full(q, b.x->qpos); mj_kinematics(b.m, b.x); const double *a = b.x->xpos + 3 * mj_name2id(b.m, mjOBJ_BODY, "calcn_l"), *c = b.x->xpos + 3 * mj_name2id(b.m, mjOBJ_BODY, "tibia_r"); stepOut = Vector2d(c[1] - a[1], a[0] - c[0]); }
	b.bHandB[0] = mj_name2id(b.m, mjOBJ_BODY, "thirdmc_r"); b.bHandB[1] = mj_name2id(b.m, mjOBJ_BODY, "thirdmc_l"); swungAt = -1; handUp = -1; handAt = 0; what = KNEEL; stage = 0; while ((folded ? FOLD : KN)[stage].until <= row) stage++; held = spent = t = 0; for (int k = 0; k < b.n; k++) from[k] = b.d->qpos[b.ind[k]]; double h = 0; for (int s = 0; s < 2; s++) h += b.d->xpos[3 * b.bCal[s]] * 0; b.adopt(); { Matrix3d W; for (int a = 0; a < 9; a++) W(a / 3, a % 3) = way[(int)row][b.n + a]; Matrix3d A = Map<const Matrix<double, 3, 3, RowMajor>>(b.d->xmat + 9 * mj_name2id(b.m, mjOBJ_BODY, "pelvis")) * W.transpose(); b.heading = atan2(A(1, 0) - A(0, 1), A(0, 0) + A(1, 1)); } b.active = true; b.track.on = true; b.track.anchor.clear(); b.track.leave.assign(b.m->nbody, 0); b.track.keep.assign(b.m->nbody, 0);
	foot_ = b.d->xpos[3 * mj_name2id(b.m, mjOBJ_BODY, "tibia_r") + 2] < b.d->xpos[3 * mj_name2id(b.m, mjOBJ_BODY, "tibia_l") + 2] ? 1 : 0;       // the knee that is lower stays down
}
void Crawler::tickKneel() {
	const KneelGait &g = kneel; MuscleBody::Track &T = b.track; mj_forward(b.m, b.d); const Stage *ST = folded ? FOLD : KN; const int LAST = folded ? 2 : 5; const Stage &S_ = ST[stage]; bool flip = foot_ == 0; auto src = [&](int p) { return flip ? p ^ 1 : p; };
	static const char *nm[10] = {"toes_r", "toes_l", "calcn_r", "calcn_l", "tibia_r", "tibia_l", "thirdmc_r", "thirdmc_l", "ulna_r", "ulna_l"}; Vector2d aim(0, 0); double sum = 0; for (int p = 0; p < 10; p++) if (S_.on[src(p)] > 0) { const double *x = b.d->xpos + 3 * mj_name2id(b.m, mjOBJ_BODY, nm[p]); aim += S_.on[src(p)] * Vector2d(x[0], x[1]); sum += S_.on[src(p)]; } aim /= sum; if (!folded && (stage == 2 || stage == 3)) { Vector2d si(cos(b.heading), sin(b.heading)); aim += si * (foot_ ? 1 : -1) * (stage == 2 ? g.inside : g.fall); }   // a little to the side of the coming foot: it falls onto it
	for (int i = 0; i < b.m->nbody; i++) { int p = partOf[i] >= 0 ? src(partOf[i]) : -1; T.leave[i] = p >= 0 && S_.off[p]; T.keep[i] = p >= 0 && S_.on[p] > 0 && !S_.off[p]; }
	Vector2d com(b.d->subtree_com[0], b.d->subtree_com[1]); double off = (com - aim).norm(), sp = comSpeed().norm(); double rate = g.pace * (!folded && stage == THROUGH ? g.swift : min(1., max(0., 1.6 - T.error / g.err))); if (t < .3) rate = 0; if (row + rate * 20 * b.dt >= S_.until - 1e-6) { held += b.dt; if ((off < g.near_ && sp < g.slow && T.error < 1.3 * g.err) || held > g.patience) { if (stage < LAST) stage++; held = 0; } else rate = 0; }
	double last = min(g.last, way.size() - 1.); row = min(last, row + rate * 20 * b.dt); int i = min((int)row, (int)way.size() - 2); double x = row - i; VectorXd q(b.n), v = VectorXd::Zero(b.n); Matrix3d R[2];
	auto at = [&](int r, int k) { return way[r][k]; }; for (int k = 0; k < b.n; k++) { q[k] = (1 - x) * at(i, k) + x * at(i + 1, k); v[k] = rate * 20 * (at(i + 1, k) - at(i, k)); } for (int m = 0; m < 2; m++) for (int a = 0; a < 9; a++) R[m](a / 3, a % 3) = (1 - x) * at(i, b.n + 9 * m + a) + x * at(i + 1, b.n + 9 * m + a);
	if (flip) { VectorXd q0 = q, v0 = v; for (int k = 0; k < b.n; k++) { string s = mj_id2name(b.m, mjOBJ_JOINT, b.ind[k]); int o = -1; if (s.size() > 2 && s[s.size() - 2] == '_') { s[s.size() - 1] = s.back() == 'r' ? 'l' : 'r'; o = b.jointIndex(s); } if (o >= 0) { q[k] = q0[o]; v[k] = v0[o]; } } for (int m = 1; m < 3; m++) if (S[m] >= 0) { q[S[m]] *= -1; v[S[m]] *= -1; } Matrix3d M = Vector3d(-1, 1, 1).asDiagonal(); for (auto &r : R) r = M * r * M; }
	Matrix3d Z = AngleAxisd(b.heading, Vector3d::UnitZ()).toRotationMatrix(); for (auto &r : R) { JacobiSVD<Matrix3d> sv(r, ComputeFullU | ComputeFullV); r = Z * sv.matrixU() * sv.matrixV().transpose(); }
	double y = min(1., t / g.blend); y = y * y * (3 - 2 * y); T.q = (1 - y) * from + y * q; T.v = y * v; T.pelvis = R[0]; T.torso = R[1]; T.height = (1 - x) * at(i, b.n + 18) + x * at(i + 1, b.n + 18); T.joints = g.joints; T.learn = g.learn; T.stops = g.stops; T.stiff = g.stiff; T.damp = 1.8 * sqrt(g.stiff); T.trunk = g.trunk * (.2 + .8 * y); T.up = stage == LAST ? g.push : g.up; T.footPull = g.pull; T.across = g.across; T.stick = g.stick; T.target = aim; T.foot = -1;
	if (folded && stage < 2) {                                               // hands planted too far out can't push it back over its feet: it walks them in, one after the other
		Vector2d f(sin(b.heading), -cos(b.heading)), si(cos(b.heading), sin(b.heading)), tm(0, 0); for (const char *n : {"toes_r", "toes_l"}) { const double *x = b.d->xpos + 3 * mj_name2id(b.m, mjOBJ_BODY, n); tm += .5 * Vector2d(x[0], x[1]); }
		double out[2]; for (int s = 0; s < 2; s++) out[s] = (Vector2d(b.d->xpos[3 * b.bHandB[s]], b.d->xpos[3 * b.bHandB[s] + 1]) - tm).dot(f); int far = out[0] > out[1] ? 0 : 1;
		if (handUp < 0 && out[far] > g.handIn + .05 && spent - handAt > g.handRest && spent > .25) { handUp = far; handAt = spent; const double *x = b.d->xpos + 3 * b.bHandB[far]; swungFrom = V3_(x[0], x[1], x[2]); Vector2d p(x[0], x[1]); double go = max(g.handIn, out[far] - g.handStep), sd = (p - tm).dot(si) * (far ? 1 : -1); Vector2d to = tm + f * go + si * (far ? 1 : -1) * min(.3, max(.16, sd)); handTo = V3_(to[0], to[1], .035); }
		if (handUp >= 0) { double u = min(1., (spent - handAt) / g.handTime), w = u * u * (3 - 2 * u), dw = 6 * u * (1 - u) / g.handTime; T.foot = 2 + handUp; T.footAt = swungFrom + w * (handTo - swungFrom); T.footVel = dw * (handTo - swungFrom); T.footAt[2] += .07 * 4 * u * (1 - u); T.footVel[2] += .07 * 4 * (1 - 2 * u) / g.handTime;
			for (int i = 0; i < b.m->nbody; i++) if (partOf[i] == 6 + handUp || partOf[i] == 8 + handUp) T.leave[i] = 1; if (u >= 1) { handUp = -1; handAt = spent; } }
		if (handUp >= 0 || out[far] > g.handIn + .05) { held = 0; if (row > S_.until - 1) row = S_.until - 1; }
	}
	if (!folded && stage == THROUGH) {                                                  // the foot in the air goes to where the drawing has it, measured from the knee on the floor
		int k = foot_; const double *c = b.d->xpos + 3 * b.bCal[k], *kn = b.d->xpos + 3 * mj_name2id(b.m, mjOBJ_BODY, k ? "tibia_r" : "tibia_l"); if (swungAt != stage) { swungAt = stage; swungFrom = V3_(c[0], c[1], c[2]); } double r0 = ST[stage - 1].until, r1 = S_.until - 1, w = min(1., max(0., (row - r0) / (r1 - r0))), z = w * w * (3 - 2 * w), dz = 6 * w * (1 - w) / (r1 - r0) * rate * 20;
		Vector2d f(sin(b.heading), -cos(b.heading)), si(cos(b.heading), sin(b.heading)); Vector2d to = Vector2d(kn[0], kn[1]) + f * (stepOut[0] + g.short_) + si * (k ? 1 : -1) * max(g.apart, stepOut[1]);
		T.foot = k; double up_ = g.clear; T.footAt.head<2>() = swungFrom.head<2>() + z * (to - swungFrom.head<2>()); T.footAt[2] = swungFrom[2] + z * (b.flatZ - swungFrom[2]) + up_ * 4 * w * (1 - w); T.footVel.head<2>() = dz * (to - swungFrom.head<2>()); T.footVel[2] = dz * (b.flatZ - swungFrom[2]) + up_ * 4 * (1 - 2 * w) / (r1 - r0) * rate * 20;
	}
	else swungAt = -1; b.tick(T.q, 0); t += 2 * b.dt; spent += b.dt;
	double head_ = b.d->xpos[3 * b.bHead + 2];
	if (row >= last - .01 && head_ > 1.15 && off < .1 && sp < .3) { T.on = false; b.adopt(); stood = true; what = OFF; return; }
	if (b.d->subtree_com[2] < .16 || spent > 16 || (folded ? b.d->subtree_com[2] < .25 : stage >= 2 && head_ < .5)) { T.on = false; sit(); }
}
