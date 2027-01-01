// Teaches the blows to land hard. coach_arms_N.exe <model> <stand.txt> <rake|overhead|backhand|jab|club> <minutes> <gaits folder> [check]
// A try: he stands with his arms up, strikes at a face 40 to 56 cm away, a little to one side, higher or lower, and has to stay on his feet. A blow counts as a good one from 4 m/s.
#include "arms.h"
#include <algorithm>
#include <atomic>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <map>
#include <random>
#include <sstream>
#include <string>
#include <thread>
#include <vector>
using V3 = Eigen::Vector3d; using Eigen::VectorXd; using Eigen::MatrixXd; using namespace std; typedef Move::Key K; typedef chrono::steady_clock Clock;
static mjModel *BASE; static VectorXd STAND; static vector<K> K0; static const int N = 46; static double GOOD = 4; static bool LOW = false, CLUB = false;      // LOW: "low_rake" and so on, the same blow with the lower pair of arms of a body that has one. CLUB: with a pipe in that hand, whose end goes faster
static map<string, vector<K>> START = {{"rake", {{.45,{0,125,-30,118,15,0,-28},-26,8},{.75,{-8,132,-35,118,15,0,-30},-30,9},{.93,{70,98,10,34,25,0,0},8,-14},{1.15,{115,42,38,34,45,0,25},28,-22},{1.5,{112,36,35,45,50,0,15},20,-15},{2.2,{64,50,15,75,45,0,-8},0,0}}},
	{"overhead", {{.45,{50,150,5,100,0,0,-20},-10,12},{.75,{50,158,5,105,0,0,-25},-12,13},{.92,{80,95,10,28,10,0,0},4,-14},{1.12,{85,40,15,25,20,0,15},10,-24},{1.4,{85,35,15,35,25,0,10},8,-18},{2.1,{64,50,15,75,45,0,-8},0,0}}},
	{"backhand", {{.4,{128,90,55,115,60,0,15},24,2},{.68,{130,94,58,118,60,0,18},28,2},{.86,{55,88,10,35,30,0,-5},0,-8},{1.05,{-12,86,-20,25,10,0,-15},-24,-6},{1.4,{-8,75,-15,40,20,0,-10},-16,-4},{2.0,{64,50,15,75,45,0,-8},0,0}}},
	{"club", {{.45,{8,112,-20,104,8,-4,-9},-12,7},{.85,{20,118,-15,105,10,-5,-10},-16,8},{1.13,{72,88,10,30,25,15,0},6,-12},{1.38,{118,45,40,40,40,20,5},20,-16},{1.65,{108,46,34,48,42,12,2},13,-10},{2.1,{64,50,15,75,45,0,-8},0,0}}},
	{"jab", {{.3,{25,48,5,128,20,0,-10},-16,4},{.45,{22,50,5,132,20,0,-12},-20,5},{.60,{82,84,20,14,40,0,0},14,-12},{.74,{84,80,20,16,45,0,5},20,-15},{.95,{80,70,20,60,45,0,0},8,-6},{1.4,{64,50,15,75,45,0,-8},0,0}}}};
static Move unpack(const VectorXd &p) {
	Move m; m.keys = K0; m.strike = 2; m.seek = true; if (CLUB) { m.far = .2; m.up = -.25; } double t = 0, was = 0;
	for (int i = 0; i < 4; i++) { K &k = m.keys[i]; double dt = K0[i].t - was; was = K0[i].t; t += max(i < 2 ? .12 : .08, dt * exp(.35 * p[i * 11])); k.t = t; for (int j = 0; j < 7; j++) k.arm[j] = K0[i].arm[j] + (i < 2 ? 14 : 22) * p[i * 11 + 1 + j]; k.twist = K0[i].twist + 8 * p[i * 11 + 8]; k.lean = K0[i].lean + 6 * p[i * 11 + 9]; }
	for (int i = 4; i < 6; i++) m.keys[i].t = K0[i].t - K0[3].t + t; m.strong = min(2.2, max(.6, 1.2 * exp(.3 * p[44]))); m.fast = min(5., max(.8, 1.6 * exp(.4 * p[45]))); return m;
}
struct Out { double score = 0, speed = 0; bool good = false; const char *why = ""; };
static Out blow(const VectorXd &p, int seed) {
	mt19937 r(seed * 7919 + 13); uniform_real_distribution<double> u; Out o; mjModel *m = mj_copyModel(nullptr, BASE); { MuscleBody b; b.init(m); b.touch.init(m); b.start(STAND); b.autostep = false; Arms a(b, m); Move mv = unpack(p); VectorXd hold = b.qr; int side = (seed & 1) + (LOW ? 2 : 0); const char *z = side & 1 ? "_l" : "_r", *y = side & 1 ? "_r" : "_l"; if (CLUB) a.take(Arms::CLUB, side);
		for (const char *w : {z, y}) { struct { const char *n; double v; } J[] = {{"shoulder_elv", w == y ? 60 + 30 * u(r) : 40 + 30 * u(r)}, {"elbow_flexion", 45 + 50 * u(r)}, {"elv_angle", 50 + 30 * u(r)}}; for (auto &e : J) { int j = b.jointIndex(string(e.n) + w); if (j >= 0) hold[j] = e.v / 57.3; } }
		for (const char *w : {"_r", "_l"}) { struct { const char *n; double v; } J[] = {{"low_shoulder_elv", 34 + 26 * u(r)}, {"low_elv_angle", 50 + 30 * u(r)}, {"low_elbow_flexion", 46 + 48 * u(r)}}; for (auto &e : J) { int j = b.jointIndex(string(e.n) + w); if (j >= 0) hold[j] = e.v / 57.3; } }      // a second pair is held low and forward, as in the game
		VectorXd q = hold; for (int i = 0; i < 50; i++) b.tick(hold, 0); double D = CLUB ? .68 + .32 * u(r) : .40 + .16 * u(r), X = .12 * (u(r) - .5) * 2, Z = 1.28 + .16 * u(r); a.strike(mv, side, V3(X, -D, Z)); bool up = true; double sway = 0; int T = int(mv.keys.back().t * 100) + 40;
		for (int i = 0; i < T && up; i++) { q = hold; q[a.jTwist] += a.twist; q[a.jLean] += a.lean; b.tick(q, 0); a.after(); sway = max(sway, b.comerr.head<2>().norm()); if (!(b.d->subtree_com[2] > .78)) up = false; }
		o.speed = a.hit ? a.hitSpeed : 0; o.score = (up ? 0 : -6) - 10 * min(.4, sway) - 6 * min(.6, a.nearest) + (a.hit ? 1 + 1.3 * min(a.hitSpeed, 9.) : 0) + .15 * min(a.topSpeed, 10.); o.good = up && a.hit && a.hitSpeed >= GOOD; o.why = !up ? "falls over with it" : !a.hit ? "misses" : "lands, but too softly"; }
	mj_deleteModel(m); return o;
}
int main(int c, char **v) {
	if (c < 6) return 1; BASE = mj_loadModel(v[1], nullptr); if (!BASE) { printf("cannot open %s\n", v[1]); return 1; } MuscleBody::prepare(BASE); mju_user_warning = [](const char *) {}; { ifstream f(v[2]); vector<double> q; double x; while (f >> x) q.push_back(x); STAND = Eigen::Map<VectorXd>(q.data(), q.size()); }
	string kind = v[3], file = string(v[5]) + "/" + kind + ".txt"; LOW = kind.rfind("low_", 0) == 0; const string like = LOW ? kind.substr(4) : kind; if (!START.count(like)) return 1; CLUB = like == "club"; if (LOW && mj_name2id(BASE, mjOBJ_BODY, "low_thirdmc_r") < 1) return 1; K0 = START[like]; double mins = atof(v[4]); int TH = getenv("THREADS") ? atoi(getenv("THREADS")) : 0; if (TH < 1) TH = max(1u, thread::hardware_concurrency()); int seed0 = getenv("SEED") ? atoi(getenv("SEED")) : 1;
	auto all = [&](const vector<VectorXd> &X, int s0, int n) { vector<vector<Out>> R(X.size(), vector<Out>(n)); atomic<int> next{0}; int tot = X.size() * n; vector<thread> th; for (int t = 0; t < TH; t++) th.emplace_back([&] { for (int j; (j = next++) < tot;) R[j / n][j % n] = blow(X[j / n], s0 + j % n); }); for (auto &t : th) t.join(); return R; };
	VectorXd best = VectorXd::Zero(N), mean; double sg = .5; int gen = 0; { ifstream f(file); if (!f.good() && LOW) f.open(string(v[5]) + "/" + like + ".txt"); string l;      // nothing learned yet: as the arm above does it
		 while (getline(f, l)) { istringstream s(l); string k; s >> k; if (k == "best") for (int i = 0; i < N; i++) s >> best[i]; if (k == "generation") s >> gen; } } if (gen) sg = .3; mean = best;
	auto judge = [&](const VectorXd &x, int s0, int n, double &speed, int &good, map<string, int> &why) { auto R = all({x}, s0, n); double s = 0; speed = 0; good = 0; for (auto &o : R[0]) { s += o.score / n; speed += o.speed / n; good += o.good; if (!o.good) why[o.why]++; } return s; };
	auto save = [&](const VectorXd &x) { double sp; int g; map<string, int> why; judge(x, 900000, 40, sp, g, why); int bad = 40 - g; Move m = unpack(x); string t = file + ".tmp"; { ofstream o(t); o.precision(6); o << "generation " << gen << "\narrived " << g << " of 40\nfalls "; vector<pair<int, string>> w; for (auto &e : why) w.push_back({-e.second, e.first}); sort(w.begin(), w.end()); for (size_t i = 0; i < w.size(); i++) o << (i ? ", " : "") << 100 * -w[i].first / max(1, bad) << "% " << w[i].second; o << "\nspeed " << sp << "\nn 99\njson {\"keys\": ["; for (size_t i = 0; i < m.keys.size(); i++) { K &k = m.keys[i]; o << (i ? ", [" : "[") << k.t << ", ["; for (int j = 0; j < 7; j++) o << (j ? ", " : "") << k.arm[j]; o << "], " << k.twist << ", " << k.lean << "]"; } o << "], \"strong\": " << m.strong << ", \"fast\": " << m.fast << "}\nbest"; for (int i = 0; i < N; i++) o << ' ' << x[i]; o << "\nend\n"; } remove(file.c_str()); rename(t.c_str(), file.c_str()); printf("%s: %d of 40 land at %.0f m/s or more, %.1f m/s on average\n", kind.c_str(), g, GOOD, sp); fflush(stdout); };
	if (c > 6) { save(best); return 0; } save(best);
	int L = max(24, TH), MU = L / 2; VectorXd w(MU); for (int i = 0; i < MU; i++) w[i] = log(MU + .5) - log(i + 1); w /= w.sum(); double me = 1 / w.squaredNorm(), cc = (4 + me / N) / (N + 4 + 2 * me / N), cs = (me + 2) / (N + me + 5), c1 = 2 / ((N + 1.3) * (N + 1.3) + me), cm = min(1 - c1, 2 * (me - 2 + 1 / me) / ((N + 2.) * (N + 2) + me)), dp = 1 + 2 * max(0., sqrt((me - 1) / (N + 1)) - 1) + cs, chi = sqrt(N) * (1 - 1. / (4 * N) + 1. / (21. * N * N));
	MatrixXd C = MatrixXd::Identity(N, N), B = C; VectorXd Dg = VectorXd::Ones(N), pc = VectorXd::Zero(N), ps = pc; mt19937 r(seed0 * 31 + gen); normal_distribution<double> g; auto t0 = Clock::now(); auto spent = [&] { return chrono::duration<double>(Clock::now() - t0).count() / 60; }; double told = 0;
	while (spent() < mins) {
		vector<VectorXd> X; for (int i = 0; i < L; i++) { VectorXd z(N); for (int j = 0; j < N; j++) z[j] = g(r); X.push_back(i ? VectorXd((mean + sg * (B * Dg.cwiseProduct(z))).cwiseMax(-2.5).cwiseMin(2.5)) : mean); } auto R = all(X, 100 + 10 * gen, 6); vector<pair<double, int>> f; for (int i = 0; i < L; i++) { double s = 0; for (auto &o : R[i]) s += o.score / 6; f.push_back({-(s - .02 * X[i].squaredNorm()), i}); } sort(f.begin(), f.end());
		VectorXd old = mean; mean.setZero(); for (int i = 0; i < MU; i++) mean += w[i] * X[f[i].second]; VectorXd y = (mean - old) / sg; ps = (1 - cs) * ps + sqrt(cs * (2 - cs) * me) * (B * (Dg.cwiseInverse().cwiseProduct(B.transpose() * y))); bool h = ps.norm() / sqrt(1 - pow(1 - cs, 2 * (gen % 1000 + 1))) < (1.4 + 2. / (N + 1)) * chi; pc = (1 - cc) * pc + (h ? sqrt(cc * (2 - cc) * me) : 0) * y; C = (1 - c1 - cm) * C + c1 * (pc * pc.transpose()); for (int i = 0; i < MU; i++) { VectorXd e = (X[f[i].second] - old) / sg; C += cm * w[i] * (e * e.transpose()); } sg *= exp(cs / dp * (ps.norm() / chi - 1)); sg = min(1.2, max(.05, sg)); if (gen % 4 == 0) { Eigen::SelfAdjointEigenSolver<MatrixXd> es((C + C.transpose()) / 2); B = es.eigenvectors(); Dg = es.eigenvalues().cwiseMax(1e-8).cwiseSqrt(); } gen++;
		if (gen % 10 == 0 || spent() >= mins) { double s1, s2; int g1, g2; map<string, int> w1, w2; double a = judge(mean, 500000 + 50 * gen, 30, s1, g1, w1), b = judge(best, 500000 + 50 * gen, 30, s2, g2, w2); printf("gen %d: %.2f (%.1f m/s, %d of 30) against %.2f (%.1f m/s, %d of 30), spread %.2f, %.1f min\n", gen, a, s1, g1, b, s2, g2, sg, spent()); fflush(stdout); if (a > b) best = mean; if (spent() - told > 4) { told = spent(); save(best); } }
	}
	save(best); return 0;
}
