// tune: finds walking settings by trying thousands of walks. Muscles only, flat floor, target 4 m away.
//   tune --model demon.mjb --pose demon.json [--cases intact,quads,...] [--threads N] [--minutes M] [--out gaits] [--pop N] [--tries N] [--sigma S] [--fresh]
// Every generation is saved to <out>/<case>.txt; run it again and it carries on. The best settings so far are the "best" line there.
#include "muscle_body.h"
#include <atomic>
#include <chrono>
#include <cstdio>
#include <cstring>
#include <fstream>
#include <iostream>
#include <memory>
#include <mutex>
#include <random>
#include <regex>
#include <sstream>
#include <thread>
#ifdef _WIN32
#include <direct.h>
#define MKDIR(p) _mkdir(p)
#else
#include <sys/stat.h>
#define MKDIR(p) mkdir(p, 0755)
#endif
using namespace std; using Eigen::MatrixXd; using Eigen::VectorXd; using V2 = Eigen::Vector2d; using Clock = chrono::steady_clock;
struct Case { const char *name, *rx; int kind; };                          // kind: 1 torn, 2 seized, 3 shot at while walking, 4 standing and shoved (tunes the steps that save it)
static const Case CASES[] = {{"intact", "", 0}, {"shot", "", 3}, {"quads_r", "(vas|recfem).*_r", 1}, {"glutes_r", "gl(med|min).*_r", 1}, {"calf_r", "(gas|soleus).*_r", 1}, {"shin_r", "(tibant|edl|ehl).*_r", 1}, {"hamstrings_seized_r", "(bf|semi).*_r", 2}, {"thigh_all_r", "(vas|recfem|bf|semi).*_r", 1}, {"both_quads", "(vas|recfem).*", 1}, {"leg_dead_r", "(gl(med|min|max)|vas|recfem|bf|semi|gas|soleus|tibant|tibpost|add|edl|ehl|fdl|fhl|per).*_r", 1}, {"rescue", "", 4}};
static mjModel *M; static VectorXd HOME; static vector<vector<char>> HIT;
static Gait limp(const Gait &from, int cs) {                                // a first guess by hand for each injury, to start the search near something sensible
	Gait g = from; string n = CASES[cs].name; if (n == "quads_r" || n == "thigh_all_r" || n == "leg_dead_r") { g.straight[0] = 1; g.tall[1] = .02; g.reach[0] = .2; g.reach[1] = .6; g.lift[0] = .02; g.lift[1] = .035; g.speed = .3; g.bend[0] = .1; g.swingPull = 20; g.footPush = 50; g.swing[0] = .48; g.swing[1] = .48; g.both = .16; g.outward[0] = g.outward[1] = 1.2; g.whole = .8; }
	if (n == "both_quads") { g.straight[0] = g.straight[1] = 1; g.swingPull = 20; g.footPush = 50; g.reach[0] = g.reach[1] = .3; g.lift[0] = g.lift[1] = .02; g.speed = .2; g.bend[0] = g.bend[1] = .1; g.whole = .8; }
	if (n == "glutes_r") { g.sway[0] = .2; g.swing[1] = .36; g.reach[1] = .5; g.speed = .3; g.whole = .8; } if (n == "shin_r") { g.lift[0] = .08; g.whole = .8; g.speed = .3; } if (n == "calf_r") { g = Gait(); g.toePress[0] = -.03; }
	if (n == "hamstrings_seized_r") { g.crouch = .05; g.speed = .3; g.reach[0] = .5; g.whole = .8; } return g; }
struct Result { double score, dist, speed; bool arrived, fell; };
static Result walk(MuscleBody &s, const Gait &g, int cs, int seed) {
	mt19937 rng(seed * 7919 + 13); normal_distribution<double> n; uniform_real_distribution<double> u; mj_resetData(M, s.d); bool shoved = CASES[cs].kind == 4; (shoved ? s.rescue : s.gait) = g; VectorXd q = HOME; for (int i = 0; i < s.n; i++) if (!s.isRoot[i]) q[i] += .02 * n(rng);
	s.health.setOnes(); s.seized.setZero(); s.com0[2] = 0; q = s.start(q); auto wound = [&] { for (int i = 0; i < s.nu; i++) if (HIT[cs][i]) { if (CASES[cs].kind == 1) s.health[i] = 0; else s.seized[i] = 1; } s.gait = g; s.speed = g.speed; }; bool hurt = CASES[cs].kind == 1 || CASES[cs].kind == 2, midway = hurt && seed % 2; double hitAt = 1.2 + 1.5 * u(rng); if (midway) s.gait = Gait(); else if (hurt) wound();   // half the time it is hit while walking, as in the game
	double ang = .3 * n(rng), kick = 1.5 + 3 * u(rng), kd = 6.283 * u(rng), best = 4, eff = 0, bob = 0, arr = -1, fell = -1, up = 0; V2 a0 = s.where(), G = a0 + 4 * V2(sin(ang), -cos(ang)); const double TMAX = 20; int k = 0;
	if (shoved) { // 10 to 34 newton-seconds from any side; score: seconds up, and standing quietly again
		double J = 16 + 5. * (seed % 5) + 2 * u(rng), T = 0; kd = 6.283 * ((seed * 5 % 8) + u(rng)) / 8; bool quiet = false; for (; k < 500; k++) { T = k * s.dt; if (k == 30) s.pushes.push_back({s.bTorso, {J / .15 * cos(kd), J / .15 * sin(kd), 0}, Eigen::Map<Eigen::Vector3d>(M->body_ipos + 3 * s.bTorso), .15}); s.tick(q, 0); eff += s.a.mean(); if (!(s.d->subtree_com[2] > .55)) { fell = T; break; } if (k > 150 && s.mode == MuscleBody::STAND) { quiet = true; if (k > 260) break; } }
		Result r; r.fell = fell >= 0; r.arrived = !r.fell && quiet; r.dist = J; r.speed = s.steps; r.score = (r.fell ? 3 * T / 5 : 14 + (quiet ? 4 : 0) - .3 * s.steps) - 6 * eff / max(1, k); return r; }
	for (; k < TMAX / s.dt; k++) {
		double T = k * s.dt; if (midway && T >= hitAt) { midway = false; wound(); } if (k == 30) s.walkTo(G[0], G[1], 0, .7); if (k % 20 == 0) s.pushes.push_back({s.bTorso, {4 * n(rng), 4 * n(rng), 0}, {0, 0, 0}, .2}); if (CASES[cs].kind == 3 && fabs(T - kick) < .005) s.pushes.push_back({s.bTorso, {200 * cos(kd), 200 * sin(kd), 0}, {0, 0, .1}, .03});
		double h0 = s.d->xpos[3 * s.bHead + 2]; s.tick(q, 0); eff += s.a.mean(); { double vz = (s.d->xpos[3 * s.bHead + 2] - h0) / s.dt; bob += vz * vz; } double D = (G - s.where()).norm(); if (!(D < 100)) { fell = T; break; } best = min(best, D); if (arr < 0 && D < .8) arr = T; if (s.d->subtree_com[2] < .55 || s.d->xpos[3 * s.bHead + 2] < .95) { fell = T; break; } if (arr > 0 && T > arr + 1.2) break;
	}
	Result r; r.fell = fell >= 0; r.arrived = arr > 0 && !r.fell; r.dist = 4 - best; double T = k * s.dt; r.speed = r.arrived ? 3.2 / (arr - .3) : r.dist / max(T, 1.); eff /= max(1, k);
	r.score = 10 * min(r.dist, 3.2) / 3.2 + (r.arrived ? 10 + 8 * min(r.speed, .8) : 2.5 * min(T, TMAX) / TMAX - (r.fell ? 1 : 0)) - 6 * eff - (r.arrived ? 14 * max(0., sqrt(bob / max(1, k)) - .05) : 0); return r;
}
struct Search {                                                             // CMA-ES in scaled settings
	int n, lam, mu; vector<int> id; VectorXd mean, pc, ps, w; MatrixXd C, B; VectorXd D; double sigma, mueff, cc, cs, c1, cmu, ds, chi; int gen = 0; double bestS = -1e9; VectorXd bestX; int bestArr = 0, bestN = 0;
	static double lo(int i) { return gaitInfo[i].lo; } static double hi(int i) { return gaitInfo[i].hi; }
	Search(const Gait &g, int pop, double sg) { for (int i = 0; i < Gait::N; i++) if (gaitInfo[i].step > 0) id.push_back(i); n = id.size(); lam = pop; mu = lam / 2; w.resize(mu); for (int i = 0; i < mu; i++) w[i] = log(mu + .5) - log(i + 1.); w /= w.sum(); mueff = 1 / w.squaredNorm(); mean = enc(g); bestX = mean; sigma = sg; pc = ps = VectorXd::Zero(n); C = B = MatrixXd::Identity(n, n); D = VectorXd::Ones(n);
		cc = (4 + mueff / n) / (n + 4 + 2 * mueff / n); cs = (mueff + 2) / (n + mueff + 5); c1 = 2 / (pow(n + 1.3, 2) + mueff); cmu = min(1 - c1, 2 * (mueff - 2 + 1 / mueff) / (pow(n + 2., 2) + mueff)); ds = 1 + 2 * max(0., sqrt((mueff - 1) / (n + 1)) - 1) + cs; chi = sqrt(n) * (1 - 1. / (4 * n) + 1. / (21. * n * n)); }
	VectorXd enc(const Gait &g) const { VectorXd x(n); for (int i = 0; i < n; i++) x[i] = g.data()[id[i]] / gaitInfo[id[i]].step; return x; }
	Gait dec(const VectorXd &x) const { Gait g; for (int i = 0; i < n; i++) g.data()[id[i]] = min(hi(id[i]), max(lo(id[i]), x[i] * gaitInfo[id[i]].step)); return g; }
	void update(vector<VectorXd> &X, vector<double> &f) {
		vector<int> o(X.size()); for (size_t i = 0; i < o.size(); i++) o[i] = i; sort(o.begin(), o.end(), [&](int a, int b) { return f[a] > f[b]; }); VectorXd old = mean; mean.setZero(); for (int i = 0; i < mu; i++) mean += w[i] * X[o[i]]; VectorXd y = (mean - old) / sigma; ps = (1 - cs) * ps + sqrt(cs * (2 - cs) * mueff) * (B * (B.transpose() * y).cwiseQuotient(D)); bool h = ps.norm() / sqrt(1 - pow(1 - cs, 2. * (gen + 1))) / chi < 1.4 + 2. / (n + 1);
		pc = (1 - cc) * pc + (h ? sqrt(cc * (2 - cc) * mueff) : 0) * y; MatrixXd R = MatrixXd::Zero(n, n); for (int i = 0; i < mu; i++) { VectorXd z = (X[o[i]] - old) / sigma; R += w[i] * z * z.transpose(); } C = (1 - c1 - cmu) * C + c1 * (pc * pc.transpose() + (h ? 0 : cc * (2 - cc)) * C) + cmu * R; sigma *= exp(min(1., cs / ds * (ps.norm() / chi - 1))); sigma = min(sigma, 3.); gen++; decompose(); }
	void decompose() { C = .5 * (C + C.transpose()).eval(); Eigen::SelfAdjointEigenSolver<MatrixXd> e(C); B = e.eigenvectors(); D = e.eigenvalues().cwiseMax(1e-12).cwiseSqrt(); }
	void save(const string &f) const { string t = f + ".tmp"; { ofstream o(t); o.precision(10); o << "generation " << gen << "\nsigma " << sigma << "\nbestscore " << bestS << "\narrived " << bestArr << " of " << bestN << "\nn " << n << "\nnames"; for (int i : id) o << ' ' << gaitInfo[i].name; auto L = [&](const char *k, const VectorXd &v) { o << '\n' << k; for (int i = 0; i < v.size(); i++) o << ' ' << v[i]; }; Gait g = dec(bestX); VectorXd b(n); for (int i = 0; i < n; i++) b[i] = g.data()[id[i]]; L("best", b); L("bestx", bestX); L("mean", mean); L("pc", pc); L("ps", ps); for (int i = 0; i < n; i++) L("C", C.row(i)); o << "\nend\n"; } remove(f.c_str()); rename(t.c_str(), f.c_str()); }
	// settings are matched by name, so files made before a setting was added still load; the search shape is only kept if nothing changed
	bool load(const string &f, bool onlyBest) { ifstream in(f); if (!in) return false; string l, k; vector<string> names; vector<double> bx, mn, p1, p2; vector<vector<double>> c; double sg = sigma, bs = -1e9; int g = 0, ar = 0, bn = 0; bool done = false; while (getline(in, l)) { istringstream s(l); s >> k; auto V = [&](vector<double> &v) { double x; while (s >> x) v.push_back(x); }; string t; if (k == "generation") s >> g; else if (k == "sigma") s >> sg; else if (k == "bestscore") s >> bs; else if (k == "arrived") s >> ar >> t >> bn; else if (k == "names") while (s >> t) names.push_back(t); else if (k == "bestx") V(bx); else if (k == "mean") V(mn); else if (k == "pc") V(p1); else if (k == "ps") V(p2); else if (k == "C") { c.emplace_back(); V(c.back()); } else if (k == "end") done = true; }
		if (!done || bx.size() != names.size()) return false; bool same = (int)names.size() == n; for (int i = 0; i < n; i++) { if (same && names[i] != gaitInfo[id[i]].name) same = false; for (size_t j = 0; j < names.size(); j++) if (names[j] == gaitInfo[id[i]].name) { bestX[i] = bx[j]; mean[i] = onlyBest ? bx[j] : mn[j]; } }
		{ bool lev = false; for (auto &x : names) lev |= x == "level"; if (!lev) for (int i = 0; i < n; i++) if (!strcmp(gaitInfo[id[i]].name, "level")) bestX[i] = mean[i] = 1 / gaitInfo[id[i]].step; }
		if (onlyBest) return true; if (!same) { sigma = .5; return true; }                       // older settings: a good place to start, but its score meant something else
		gen = g; bestS = bs; bestArr = ar; bestN = bn; sigma = max(sg, .05); if (same && (int)c.size() == n) { for (int i = 0; i < n; i++) { pc[i] = p1[i]; ps[i] = p2[i]; for (int j = 0; j < n; j++) C(i, j) = c[i][j]; } decompose(); } return true; }
};
int main(int argc, char **argv) {
	map<string, string> a{{"model", "demon.mjb"}, {"pose", "demon.json"}, {"cases", "all"}, {"threads", "0"}, {"minutes", "30"}, {"out", "gaits"}, {"pop", "0"}, {"tries", "4"}, {"sigma", "0.7"}, {"seed", "1"}}; for (int i = 1; i < argc; i++) if (!strncmp(argv[i], "--", 2)) { string k = argv[i] + 2; if (k == "fresh" || k == "write") a[k] = "1"; else if (i + 1 < argc) a[k] = argv[++i]; }
	M = mj_loadModel(a["model"].c_str(), nullptr); if (!M) { printf("cannot open %s\n", a["model"].c_str()); return 1; } MuscleBody::prepare(M); int T = stoi(a["threads"]); if (T < 1) T = max(1u, thread::hardware_concurrency()); int pop = stoi(a["pop"]); if (pop < 8) pop = max(24, T * 2); int tries = stoi(a["tries"]); auto triesFor = [&](int cs) { return CASES[cs].kind == 4 ? tries * 5 : tries; };
	{ ifstream f(a["pose"]); string j((istreambuf_iterator<char>(f)), {}); size_t p = j.find("\"stand\":"); if (p == string::npos) { printf("cannot read %s\n", a["pose"].c_str()); return 1; } p += 9; MuscleBody s; s.init(M); HOME.resize(s.n); for (int i = 0; i < s.n; i++) { while (strchr(" [,", j[p])) p++; HOME[i] = strtod(j.c_str() + p, nullptr); p = j.find(',', p); if (p == string::npos) break; p++; } }
	int nc = sizeof CASES / sizeof *CASES; vector<int> todo; string want = "," + a["cases"] + ","; for (int c = 0; c < nc; c++) { HIT.emplace_back(M->nu, 0); if (*CASES[c].rx) { regex r(CASES[c].rx); for (int i = 0; i < M->nu; i++) HIT[c][i] = regex_match(mj_id2name(M, mjOBJ_ACTUATOR, i), r); } if (a["cases"] == "all" || want.find(string(",") + CASES[c].name + ",") != string::npos) todo.push_back(c); }
	if (todo.empty()) { printf("cases:"); for (auto &c : CASES) printf(" %s", c.name); puts(""); return 1; } MKDIR(a["out"].c_str()); auto t0 = Clock::now(); double mins = stod(a["minutes"]); auto spent = [&] { return chrono::duration<double>(Clock::now() - t0).count() / 60; };
	vector<unique_ptr<MuscleBody>> body; for (int i = 0; i < T; i++) { body.emplace_back(new MuscleBody); body.back()->init(M); } printf("%d threads, %d settings per generation, %d walks each, %.0f minutes, cases:", T, pop, tries, mins); for (int c : todo) printf(" %s", CASES[c].name); puts(""); fflush(stdout);
	auto runAll = [&](const vector<Gait> &G, int cs, int seed0, int n, vector<vector<Result>> &R) { R.assign(G.size(), vector<Result>(n)); atomic<int> next{0}; int total = G.size() * n; vector<thread> th; for (int t = 0; t < T; t++) th.emplace_back([&, t] { for (int j; (j = next++) < total;) R[j / n][j % n] = walk(*body[t], G[j / n], cs, seed0 + j % n); }); for (auto &t : th) t.join(); };
	if (a.count("check")) { int N = stoi(a["check"]); for (int cs : todo) { string file = a["out"] + "/" + CASES[cs].name + ".txt"; Search S(Gait(), pop, .5); if (!S.load(file, true)) { printf("%s: no file\n", CASES[cs].name); continue; } vector<vector<Result>> R; runAll({S.dec(S.bestX)}, cs, 700000, N, R); int k = 0, mid = 0, near_ = 0; double s = 0; for (int i = 0; i < N; i++) { k += R[0][i].arrived; near_ += R[0][i].dist > 3.1; mid += R[0][i].arrived && i % 2; s += R[0][i].score / N; } S.bestS = s; S.bestArr = k; S.bestN = N; if (a.count("write")) S.save(file); printf("%s: arrived %d of %d (%d of the %d hit mid-stride), got within reach %d, score %.2f\n", CASES[cs].name, k, N, mid, N / 2, near_, s); fflush(stdout); } return 0; }
	long walks = 0;
	for (size_t ci = 0; ci < todo.size(); ci++) {
		int cs = todo[ci]; string file = a["out"] + "/" + CASES[cs].name + ".txt"; Search S(CASES[cs].kind == 4 ? saving() : Gait(), pop, stod(a["sigma"])); VectorXd hand; bool re = !a.count("fresh") && S.load(file, false); if (!re && cs && CASES[cs].kind != 4) { if (S.load(a["out"] + "/intact.txt", true)) S.sigma = .5; hand = S.enc(limp(S.dec(S.bestX), cs)); } printf("== %s: %s\n", CASES[cs].name, re ? "carrying on" : cs ? "starting from the intact walk" : "starting fresh"); fflush(stdout); mt19937 rng(stoi(a["seed"]) + 1000 * cs + S.gen); normal_distribution<double> nd; double endAt = spent() + (mins - spent()) / (todo.size() - ci); int stale = 0;
		while (spent() < endAt) {
			vector<VectorXd> X; vector<Gait> G; for (int i = 0; i < pop; i++) { VectorXd z(S.n); for (int j = 0; j < S.n; j++) z[j] = nd(rng); VectorXd x = i == 0 ? S.mean : i == 1 ? S.bestX : hand.size() && S.gen == 0 && i < 2 + pop / 2 ? VectorXd(hand + (i == 2 ? 0 : .6 * S.sigma) * z) : VectorXd(S.mean + S.sigma * (S.B * S.D.cwiseProduct(z))); X.push_back(x); G.push_back(S.dec(x)); }
			vector<vector<Result>> R; int seed = 100 + 50 * S.gen; int nt = triesFor(cs); runAll(G, cs, seed, nt, R); walks += pop * nt; vector<double> f(pop); int top = 0; for (int i = 0; i < pop; i++) { double s = 0, worst = 1e9; for (auto &r : R[i]) { s += r.score / nt; worst = min(worst, r.score); } VectorXd over = S.enc(G[i]) - X[i]; f[i] = .8 * s + .2 * worst - .02 * over.squaredNorm(); if (f[i] > f[top]) top = i; }
			// the winner of a lucky draw meets the old best on starts neither has seen; the best's score is a running average, so luck wears off
			vector<vector<Result>> C2; int nc_ = CASES[cs].kind == 4 ? 40 : S.bestArr ? 20 : 8; runAll({G[top], S.dec(S.bestX)}, cs, 100000 + 100 * S.gen, nc_, C2); walks += 2 * nc_; double sc[2] = {0, 0}; int ar[2] = {0, 0}; double v = 0; for (int k = 0; k < 2; k++) for (auto &r : C2[k]) { sc[k] += r.score / nc_; ar[k] += r.arrived; if (!k && r.arrived) v += r.speed; }
			if (S.bestS < -1e8) { S.bestS = sc[1]; S.bestArr = ar[1]; S.bestN = nc_; } else { double k = max(.2, (double)nc_ / (S.bestN + nc_)); S.bestS += k * (sc[1] - S.bestS); S.bestArr = min(S.bestArr + ar[1], 400); S.bestN = S.bestN + nc_; if (S.bestN > 200) { S.bestArr = lround(S.bestArr * 200. / S.bestN); S.bestN = 200; } }
			if (sc[0] > max(sc[1], S.bestS)) { S.bestS = .5 * (sc[0] + max(sc[1], S.bestS)); S.bestX = S.enc(G[top]); S.bestArr = ar[0]; S.bestN = nc_; stale = 0; } else stale++;
			double d = 0; for (auto &r : C2[0]) d += r.dist / nc_; S.update(X, f); S.save(file); printf("%s gen %d: top %.2f (%.1f m, %d of %d arrive, %.2f m/s) | best %.2f (%d of %d) | spread %.2f | %ld walks, %.1f min\n", CASES[cs].name, S.gen, sc[0], d, ar[0], nc_, ar[0] ? v / ar[0] : 0, S.bestS, S.bestArr, S.bestN, S.sigma, walks, spent()); fflush(stdout); if (S.sigma < .03) { S.sigma = .4; S.C.setIdentity(); S.decompose(); S.pc.setZero(); S.ps.setZero(); S.mean = S.bestX; }
		}
	}
}
