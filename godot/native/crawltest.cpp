// crawltest demon.mjb stand.txt : drag on the floor with various damage. With "tune minutes out.txt [in.txt]" it searches for a better way.
#include "crawl.h"
#include <chrono>
#include <cstdio>
#include <random>
#include <regex>
#include <thread>
#include <algorithm>
using Eigen::VectorXd; mjModel *base; VectorXd stand;
static const char *CASE[][2] = {{"legs dead", "LEGS"}, {"both quads torn", "(recfem|vas).*"}, {"unhurt", "-"}, {"right arm dead", "ARM_R"}, {"legs dead, right forearm torn", "LEGS+FORE_R"}};
static void hurt(MuscleBody &b, const std::string &w) { for (int i = 0; i < b.nu; i++) { int leg = 0, arm = 0; const char *nm = mj_id2name(b.m, mjOBJ_ACTUATOR, i); std::string s = nm; bool r = s.size() > 2 && s.substr(s.size() - 2) == "_r"; for (int k = 0; k < b.d->moment_rownnz[i]; k++) { int j = b.d->moment_colind[b.d->moment_rowadr[i] + k]; std::string J = mj_id2name(b.m, mjOBJ_JOINT, j); if (J.find("hip_") == 0 || J.find("knee_angle_r") == 0 || J.find("knee_angle_l") == 0 || J.find("ankle") == 0) leg = 1; if (J.find("elbow") == 0 || J.find("shoulder_elv") == 0) arm = 1; }
	bool l = s.size() > 2 && s.substr(s.size() - 2) == "_l"; if (w.find("LEGS") == 0 && leg) b.health[i] = 0; if (w == "ARM_R" && arm && !l && s.find("LTp") && s.find("IL_") && s.find("MF")) b.health[i] = 0; if (w.find("FORE_R") != std::string::npos && !l && std::regex_match(s, std::regex("(FDS|FDP|FPL|FCR|FCU|PL|EC|ED|EI|AP|SUP|PT|PQ).*"))) b.health[i] = 0; if (std::regex_match(s, std::regex(w))) b.health[i] = 0; } }
struct Out { double ahead, side, effort, turned; };
static Out run(const CrawlGait &g, int cs, double secs, bool talk = false) {
	MuscleBody b; b.init(base); b.start(stand); hurt(b, CASE[cs][1]); Crawler c(b); c.g = g; VectorXd q; c.lie(q); c.start(); double x0 = 0, y0 = 0, ef = 0, f0 = 0; int n = secs * 100;
	for (int k = 0; k < n; k++) { c.tick(); if (k == 120) { x0 = b.d->subtree_com[0]; y0 = b.d->subtree_com[1]; f0 = c.facing(); } ef += b.a.mean(); if (!(fabs(b.d->qpos[2]) < 5)) return {-9, 0, 0, 0}; if (talk && k % 50 == 0) printf("   %.1f s  at %.2f %.2f  height %.2f facing %.0f down %d\n", k * .01, b.d->subtree_com[0], b.d->subtree_com[1], b.d->subtree_com[2], c.facing() * 57.3, c.faceDown()); }
	return {-(b.d->subtree_com[1] - y0), b.d->subtree_com[0] - x0, ef / n, (c.facing() - f0) * 57.3};
}
static bool load(const char *f, CrawlGait &g) { FILE *h = fopen(f, "r"); if (!h) return false; int i = 0; while (i < g.N && fscanf(h, "%lf", g.data() + i) == 1) i++; fclose(h); return i == g.N; }
static void save(const char *f, const CrawlGait &g) { FILE *h = fopen(f, "w"); for (int i = 0; i < g.N; i++) fprintf(h, "%.6g\n", g.data()[i]); fclose(h); }
int main(int c, char **v) {
	base = mj_loadModel(v[1], nullptr); MuscleBody::prepare(base); { FILE *f = fopen(v[2], "r"); std::vector<double> q; double x; while (fscanf(f, "%lf", &x) == 1) q.push_back(x); stand = Eigen::Map<VectorXd>(q.data(), q.size()); }
	CrawlGait g; if (c > 3 && std::string(v[3]) == "tune") {
		double mins = atof(v[4]); const char *out = v[5]; if (!load(out, g) && c > 6) load(v[6], g); int T = getenv("THREADS") ? atoi(getenv("THREADS")) : 1, N = g.N, P = std::max(12, T * 4); std::mt19937 R(time(0)); std::normal_distribution<double> G;
		VectorXd sc(N); for (int i = 0; i < N; i++) sc[i] = 12; sc[0] = .15; sc[20] = sc[22] = .1; sc[27] = .1; for (int i = 29; i < 33; i++) sc[i] = .25; sc[17] = 25; // step for each number
		VectorXd mean = Eigen::Map<VectorXd>(g.data(), N), var = VectorXd::Ones(N); double sigma = getenv("SIGMA") ? atof(getenv("SIGMA")) : .7, best = -9; auto t0 = std::chrono::steady_clock::now(); int gen = 0; auto mins_ = [&] { return std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count() / 60; };
		std::vector<int> cases = {0}; if (const char *e = getenv("CASES")) { cases.clear(); for (; *e; e++) if (*e >= 48 && *e < 58) cases.push_back(*e - 48); } auto score = [&](const CrawlGait &h) { double s = 0, w = 0; for (int cs : cases) { Out o = run(h, cs, 5.5); double k = cs == 0 ? 1 : .5; s += k * (o.ahead - .3 * fabs(o.side) - .004 * fabs(o.turned) * (cs == 3 ? .3 : 1) - .4 * o.effort); w += k; } return s / w; };
		while (mins_() < mins) { std::vector<VectorXd> X(P); std::vector<double> S(P); for (int i = 0; i < P; i++) { X[i] = mean; if (i) for (int k = 0; k < N; k++) X[i][k] += sigma * sqrt(var[k]) * sc[k] * G(R); X[i][0] = std::min(3., std::max(.7, X[i][0])); for (int k = 29; k < 33; k++) X[i][k] = std::min(3., std::max(.3, X[i][k])); }
			std::vector<std::thread> th; for (int t = 0; t < T; t++) th.emplace_back([&, t] { for (int i = t; i < P; i += T) { CrawlGait h; for (int k = 0; k < N; k++) h.data()[k] = X[i][k]; S[i] = score(h); } }); for (auto &t : th) t.join();
			std::vector<int> o(P); for (int i = 0; i < P; i++) o[i] = i; std::sort(o.begin(), o.end(), [&](int a, int b) { return S[a] > S[b]; }); int mu = P / 3; VectorXd nm = VectorXd::Zero(N), nv = VectorXd::Zero(N); double W = 0; for (int i = 0; i < mu; i++) { double w = log(mu + 1.) - log(i + 1.); W += w; nm += w * X[o[i]]; for (int k = 0; k < N; k++) nv[k] += w * pow((X[o[i]][k] - mean[k]) / (sigma * sc[k]), 2); }
			nm /= W; nv /= W; var = .85 * var + .15 * nv; sigma *= S[o[0]] > S[0] + .005 ? 1.03 : .93; sigma = std::min(1.2, std::max(.12, sigma)); mean = nm; if (S[o[0]] > best) { best = S[o[0]]; CrawlGait h; for (int k = 0; k < N; k++) h.data()[k] = X[o[0]][k]; save(out, h); }
			if (gen++ % 4 == 0) { printf("gen %d  best %.3f  this %.3f  middle %.3f  sigma %.2f  %.1f min\n", gen, best, S[o[0]], S[0], sigma, mins_()); fflush(stdout); } }
		load(out, g);
	} else if (c > 3) load(v[3], g);
	for (int cs = 0; cs < 5; cs++) { auto t0 = std::chrono::steady_clock::now(); Out o = run(g, cs, 10, getenv("TALK")); printf("%-32s %.2f m in 9 s (%.2f m/s), %.2f m sideways, turned %.0f deg, effort %.0f%%, %.1f s to compute\n", CASE[cs][0], o.ahead, o.ahead / 8.8, o.side, o.turned, o.effort * 100, std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count()); }
}
