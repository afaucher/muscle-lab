// walk <tries> [what]   start 4 m away, count arrivals within 0.8 m
#include "muscle_body.h"
#include <cstdio>
#include <cstring>
#include <fstream>
#include <random>
#include <regex>
#include <chrono>
#include <sstream>
#include "gaitfile.h"
using namespace std; using Eigen::VectorXd; using V2 = Eigen::Vector2d;
int main(int c, char **v) {
	mjModel *m = mj_loadModel("demon.mjb", 0); MuscleBody::prepare(m); int N = c > 1 ? atoi(v[1]) : 5; string what = c > 2 ? v[2] : "intact"; bool trace = getenv("TRACE"); double spd = getenv("V") ? atof(getenv("V")) : .45;
	string j((istreambuf_iterator<char>(*new ifstream("demon.json"))), {}); size_t p = j.find("\"stand\":") + 9;
	VectorXd home; { MuscleBody s; s.init(m); home.resize(s.n); for (int i = 0; i < s.n; i++) { home[i] = strtod(j.c_str() + p, 0); p = j.find(',', p) + 1; } }
	map<string, pair<string, bool>> D{{"intact", {"", 1}}, {"quads", {"(vas|recfem).*_r", 1}}, {"glutes", {"gl(med|min).*_r", 1}}, {"calf", {"(gas|soleus).*_r", 1}}, {"shin", {"(tibant|edl|ehl).*_r", 1}}, {"hams", {"(bf|semi).*_r", 0}}, {"shot", {"", 1}}};
	auto dm = D[what]; int ok = 0; double sp = 0, far = 0, ms = 0; long tk = 0;
	for (int t = 0; t < N; t++) {
		mt19937 rng(100 + t + (getenv("SEED") ? atoi(getenv("SEED")) : 0)); normal_distribution<double> g; MuscleBody s; s.init(m); if (getenv("P")) { double x[8]; int k = sscanf(getenv("P"), "%lf,%lf,%lf,%lf,%lf,%lf,%lf", x, x + 1, x + 2, x + 3, x + 4, x + 5, x + 6); if (k > 0) s.gait.width = x[0]; if (k > 1) s.gait.swing[0] = s.gait.swing[1] = x[1]; if (k > 2) s.gait.both = x[2]; if (k > 3) s.gait.crouch = x[3]; if (k > 4) s.gait.lean = x[4]; if (k > 5) s.gait.lift[0] = s.gait.lift[1] = x[5]; if (k > 6) s.gait.legHold = x[6]; }
		if (getenv("GAIT")) if (!loadGait(getenv("GAIT"), s.gait)) { printf("cannot read gait file %s\n", getenv("GAIT")); return 1; } if (getenv("RESCUE")) if (!loadGait(getenv("RESCUE"), s.rescue)) { printf("cannot read gait file %s\n", getenv("RESCUE")); return 1; }
		for (int i = 0; i < Gait::N; i++) if (getenv(gaitInfo[i].name)) s.gait.data()[i] = atof(getenv(gaitInfo[i].name));  if (getenv("WHOLE")) s.whole = atoi(getenv("WHOLE"));
		VectorXd q = home; for (int i = 0; i < s.n; i++) if (!s.isRoot[i]) q[i] += .02 * g(rng); q = s.start(q); if (dm.first.size()) { regex r(dm.first); for (int i = 0; i < s.nu; i++) if (regex_match(mj_id2name(m, mjOBJ_ACTUATOR, i), r)) { if (dm.second) s.health[i] = 0; else s.seized[i] = 1; } }
		double ang = .25 * g(rng); V2 a = s.where(), G = a + 4 * V2(sin(ang), -cos(ang)); double fell = -1, arr = -1, best = 4; int k = 0; double kick = 1.5 + 2 * uniform_real_distribution<>()(rng);
		for (; k < 2000; k++) {
			double T = k * s.dt; if (k == 30) s.walkTo(G[0], G[1], getenv("V") ? spd : 0, .7);
			if (k % 20 == 0) s.pushes.push_back({s.bTorso, {4 * g(rng), 4 * g(rng), 0}, {0, 0, 0}, .2}); if (what == "shot" && fabs(T - kick) < .005) { double b = uniform_real_distribution<>(0, 6.28)(rng); s.pushes.push_back({s.bTorso, {200 * cos(b), 200 * sin(b), 0}, {0, 0, 0.1}, .03}); }
			auto t0 = chrono::steady_clock::now(); s.tick(q, 0); ms += chrono::duration<double, milli>(chrono::steady_clock::now() - t0).count(); tk++; double D_ = (G - s.where()).norm(); best = min(best, D_); if (arr < 0 && D_ < .8) arr = T;
			if (trace && k % 5 == 0) { V2 w = s.where(); int wi = 0; double wr = 0; for (int i = 0; i < s.n; i++) if (fabs(s.resid[i]) > wr) { wr = fabs(s.resid[i]); wi = i; } int k0 = s.sw; const double *cp = s.d->xpos + 3 * s.bCal[k0]; double vx = 0, vy = 0; static double lx, ly; vx = (w[0] - lx) / .05; vy = (w[1] - ly) / .05; lx = w[0]; ly = w[1];
				Eigen::Matrix3d R = Eigen::Map<Eigen::Matrix<double, 3, 3, Eigen::RowMajor>>(s.d->xmat + 9 * s.bTorso); V2 st = s.footCentre(1 - k0);
				printf("%.2f %-6s sw%d st%02d com-st %+.2f %+.2f z %.3f v %+.2f %+.2f aim-st %+.2f %+.2f swfoot %+.2f %+.2f %.3f cop-st %+.2f %+.2f load %4.0f %4.0f tilt %+.2f %+.2f resid %4.0f %s act %.2f\n", T, s.phase(), s.sw, s.steps, w[0] - st[0], w[1] - st[1], s.d->subtree_com[2], vx, vy, s.footAim[0] - st[0], s.footAim[1] - st[1], cp[0] - st[0], cp[1] - .13 - st[1], cp[2], s.copWant[0] - st[0], s.copWant[1] - st[1], s.footLoad(0), s.footLoad(1), (R * s.torso0.transpose())(2, 0), (R * s.torso0.transpose())(2, 1), s.resid[wi], mj_id2name(m, mjOBJ_JOINT, s.ind[wi]), s.a.mean()); if (getenv("PATH2")) { const char *z = s.sw ? "_l" : "_r"; auto Q = [&](string n) { int i = s.jointIndex(n + z); return 57.3 * s.d->qpos[s.ind[i]]; }; auto A = [&](string n) { int i = s.jointIndex(n + z); return s.jointAcc[i]; }; printf("   path %+.3f %+.3f %.3f  foot %+.3f %+.3f %.3f | hip fl %.0f ad %.0f(acc %.0f) ro %.0f\n", s.footPath()[0] - st[0], s.footPath()[1] - .13 - st[1], s.footPath()[2], cp[0] - st[0], cp[1] - .13 - st[1], cp[2], Q("hip_flexion"), Q("hip_adduction"), A("hip_adduction"), Q("hip_rotation")); }
				if (getenv("LEG")) for (const char *jn : {"hip_flexion_r", "hip_adduction_r", "hip_rotation_r", "knee_angle_r", "ankle_angle_r", "subtalar_angle_r", "axial_rotation", "lat_bending", "flex_extension"}) { int i = s.jointIndex(jn); printf("      %-17s at %4.0f  acc %6.1f  asked %5.0f short %5.0f\n", jn, 57.3 * s.d->qpos[s.ind[i]], s.jointAcc[i], s.asked[i], s.resid[i]); } }
			if (s.d->subtree_com[2] < .55 || s.d->xpos[3 * s.bHead + 2] < 1.0) { fell = T; break; } if (arr > 0 && T > arr + 1.5) break;
		}
		far += 4 - best; bool good = arr > 0 && fell < 0; ok += good; if (good) sp += 3.2 / (arr - .3); if (N <= 6 || !good) printf("  try %d: %s at %.2f s, %d steps, closest %.2f m\n", t, fell > 0 ? "FELL" : arr > 0 ? "arrived" : "ran out of time", fell > 0 ? fell : arr, s.steps, best);
	}
	printf("%-8s %d of %d arrived, %.2f m/s, %.2f m covered, %.1f ms/tick\n", what.c_str(), ok, N, ok ? sp / ok : 0, far / N, ms / tk);
}
