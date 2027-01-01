#pragma once
// race: the search of crawltest.cpp for lessons that are scored on many starts, made to waste less time.
//   - Bad settings are dropped early: everyone tries a quarter of the starts, the better half goes on to half of them, the better half of those to all.
//   - Off the track (the middle of the search is much worse than its best for a while): back to the best, with smaller steps.
//   - Stalled (no gain for STALL generations): start again from the best with wide steps; after RESTARTS of those in vain it ends, and says so,
//     so that whoever is watching can look at how it fails and change the lesson instead of burning the rest of the time.
// Env: THREADS, EACH (settings per thread), SIGMA, STALL 12, RESTARTS 2, RSEED, TRIES (stop after so many; 0: no limit). Same state file as before (n sigma, then mean and spread per number).
#include <algorithm>
#include <atomic>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <functional>
#include <random>
#include <string>
#include <thread>
#include <vector>
struct RaceEnd { const char *why = "time"; double best = -99; int gens = 0; long tries = 0; std::vector<double> mean; };
static RaceEnd race(int N, double *x0, const std::vector<double> &lo, const std::vector<double> &hi, const std::vector<double> &sc, double mins, int starts,
		const std::function<double(const double *, int)> &one, const std::function<void(const double *)> &keep, const std::string &state = "") {
	auto env = [](const char *k, double d) { const char *v = getenv(k); return v ? atof(v) : d; };
	typedef std::vector<double> V; RaceEnd E; const int T = std::max(1, (int)env("THREADS", 1)), P = std::max(12, T * (int)env("EACH", 6)), STALL = (int)env("STALL", 12), RESTARTS = (int)env("RESTARTS", 2); const long LIMIT = (long)env("TRIES", 0);
	std::mt19937 R((unsigned)env("RSEED", (double)time(0))); std::normal_distribution<double> G; V mean(x0, x0 + N), var(N, 1), top = mean; const double S0 = env("SIGMA", .7); double sigma = S0;
	auto t0 = std::chrono::steady_clock::now(); auto el = [&] { return std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count() / 60; };
	if (state.size()) if (FILE *h = fopen(state.c_str(), "r")) { int n = 0; double s = 0; V m(N), v(N); bool ok = fscanf(h, "%d %lf", &n, &s) == 2 && n == N; for (int i = 0; ok && i < N; i++) ok = fscanf(h, "%lf %lf", &m[i], &v[i]) == 2; fclose(h); if (ok) { mean = m; var = v; sigma = s; printf("carrying on, sigma %.2f\n", sigma); } }
	std::vector<int> rungs; for (int d : {4, 2, 1}) { int n = std::max(1, (starts + d - 1) / d); if (rungs.empty() || n > rungs.back()) rungs.push_back(n); }
	std::vector<int> order(starts); for (int i = 0; i < starts; i++) order[i] = i;
	int since = 0, lost = 0, again = 0; double last = 0;
	for (;; E.gens++) {
		if (el() + last * 1.1 >= mins) break; if (LIMIT && E.tries >= LIMIT) { E.why = "tries"; break; } double g0 = el(); std::vector<V> X(P, mean); for (int i = 0; i < P; i++) for (int k = 0; k < N; k++) { if (i == 1 && E.gens) X[i][k] = top[k]; else if (i) X[i][k] += sigma * sqrt(var[k]) * sc[k] * G(R); X[i][k] = std::min(hi[k], std::max(lo[k], X[i][k])); }
		std::shuffle(order.begin(), order.end(), R);                       // another quarter first each time, or it would learn that quarter by heart
		V sum(P, 0), S(P); std::vector<int> in(P), rank; for (int i = 0; i < P; i++) in[i] = i; int done = 0;
		for (size_t r = 0; r < rungs.size(); r++) {
			const int to = rungs[r], w = to - done, n = (int)in.size() * w; V z(n); std::atomic<int> nx{0}; std::vector<std::thread> th;
			for (int t = 0; t < T; t++) th.emplace_back([&] { for (int j; (j = nx++) < n;) z[j] = one(X[in[j / w]].data(), order[done + j % w]); }); for (auto &t : th) t.join(); E.tries += n;
			for (int j = 0; j < n; j++) sum[in[j / w]] += z[j]; done = to; for (int i : in) S[i] = sum[i] / done; std::sort(in.begin(), in.end(), [&](int a, int b) { return S[a] > S[b]; });
			if (r + 1 < rungs.size()) { size_t left = std::max<size_t>(4, (in.size() + 1) / 2); std::vector<int> on(in.begin(), in.begin() + std::min(left, in.size())); for (int must : {1, 0}) if (std::find(on.begin(), on.end(), must) == on.end()) on.push_back(must);      // the middle and the best always run the whole course: they are what the rest is measured by
				std::vector<int> out; for (int i : in) if (std::find(on.begin(), on.end(), i) == on.end()) out.push_back(i); rank.insert(rank.begin(), out.begin(), out.end()); in = on; } else rank.insert(rank.begin(), in.begin(), in.end()); }
		const int b = rank[0], mu = P / 3; V nm(N, 0), nv(N, 0); double W = 0; for (int i = 0; i < mu; i++) { double w = log(mu + 1.) - log(i + 1.); W += w; for (int k = 0; k < N; k++) { nm[k] += w * X[rank[i]][k]; double d = sc[k] > 0 ? (X[rank[i]][k] - mean[k]) / (sigma * sc[k]) : 1; nv[k] += w * std::min(9., d * d); } }
		for (int k = 0; k < N; k++) { mean[k] = nm[k] / W; var[k] = std::max(.02, .85 * var[k] + .15 * nv[k] / W); } sigma = std::min(1.3, std::max(.12, sigma * (S[b] > S[0] + .005 ? 1.03 : .92)));
		const double was = E.best; if (S[b] > E.best) { E.best = S[b]; top = X[b]; keep(top.data()); } since = E.best > was + .01 * std::max(1., fabs(was)) ? 0 : since + 1; lost = S[0] < E.best - std::max(.15 * fabs(E.best), .15) ? lost + 1 : 0; const char *note = "";
		if (since >= STALL) { if (again >= RESTARTS) E.why = "stalled"; else { again++; since = lost = 0; mean = top; var.assign(N, 1); sigma = S0 * (1 + .5 * again); note = "  stalled: starting again from the best, wider"; } }
		else if (lost >= 6) { lost = 0; mean = top; sigma = std::max(.12, .5 * sigma); note = "  off the track: back to the best"; }
		last = el() - g0; printf("tries %ld  ", E.tries); printf("gen %d  best %.3f  this %.3f  middle %.3f  sigma %.2f  %.1f min%s\n", E.gens, E.best, S[b], S[0], sigma, el(), note); fflush(stdout);
		if (state.size()) if (FILE *h = fopen(state.c_str(), "w")) { fprintf(h, "%d %.6g\n", N, sigma); for (int k = 0; k < N; k++) fprintf(h, "%.8g %.8g\n", mean[k], var[k]); fclose(h); }
		if (E.why[0] == 's') { E.gens++; break; }
	}
	E.mean = mean; printf("ended: %s, best %.3f after %d generations, %ld tries, %.1f min\n", E.why, E.best, E.gens, E.tries, el()); fflush(stdout); return E;
}
