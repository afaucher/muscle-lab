// learned_test demon.mjb stand.txt getup.bin getup.bin.falls [tries]: the learned get-up in the game's own code. Gets up from each fall, hands over to the
// standing controller, and must still stand 5 s later. ONE=n prints what the network saw and said at the first look at fall n, to hold against Python's.
#include "../src/crawl.h"
#include <atomic>
#include <cstdio>
#include <fstream>
#include <thread>
int main(int c, char **v) {
	if (c < 5) { puts("learned_test demon.mjb stand.txt getup.bin falls.txt [tries]"); return 1; }
	mjModel *m = mj_loadModel(v[1], nullptr); if (!m) return 1; MuscleBody::prepare(m); auto nums = [](const char *f) { std::ifstream i(f); std::vector<double> x; double d; while (i >> d) x.push_back(d); return x; };
	std::vector<double> s = nums(v[2]), F = nums(v[4]); int n = std::min<int>(F.size() / m->nq, c > 5 ? atoi(v[5]) : 48); Eigen::VectorXd stand = Eigen::Map<Eigen::VectorXd>(s.data(), s.size());
	struct R { bool up = false, stayed = false; double t = 0, low = 9; int steps = 0; }; std::vector<R> r(n); std::atomic<int> next{0}; std::vector<std::thread> th; const int one = getenv("ONE") ? atoi(getenv("ONE")) : -1;
	for (int k = 0; k < 8; k++) th.emplace_back([&] { for (int i; (i = next++) < n;) {
		MuscleBody b; b.init(m); b.touch.init(m); b.start(stand); Crawler w(b); if (!w.learned.load(v[3], b)) { printf("refused: %s\n", w.learned.why.c_str()); exit(1); }
		mju_copy(b.d->qpos, &F[i * m->nq], m->nq); mju_zero(b.d->qvel, m->nv); mju_fill(b.d->act, .02, m->na); mj_forward(m, b.d); b.active = false; b.touch.trunkToo = false; w.what = Crawler::CRAWL; w.from.resize(b.n); if (getenv("CALM")) w.calmFor = atof(getenv("CALM")); w.getUp();
		if (i == one) { w.tick(); for (int k = 0; k < w.learned.seen.size(); k++) printf("%.5f ", w.learned.seen[k]); puts(""); for (int k = 0; k < w.learned.wish.size(); k++) printf("%.5f ", w.learned.wish[k]); puts(""); exit(0); }
		while (w.what == Crawler::LEARNED) { w.tick(); r[i].t += b.dt; } if (!w.stood) continue; r[i].up = true; b.active = true; b.touch.trunkToo = true;
		for (int k = 0; k < 500; k++) { b.tick(b.qr, 0); r[i].low = std::min(r[i].low, b.d->xpos[3 * b.bHead + 2]); } r[i].steps = b.steps; r[i].stayed = r[i].low > 1.2;
	} }); for (auto &t : th) t.join();
	int up = 0, stayed = 0; std::vector<double> t; for (int i = 0; i < n; i++) { up += r[i].up; stayed += r[i].stayed; if (r[i].up) t.push_back(r[i].t); if (!r[i].stayed) printf("fall %d: %s, %.1f s, head no lower than %.2f, %d steps\n", i, r[i].up ? "stood, then fell in the hands of the standing controller" : "did not get up", r[i].t, r[i].low, r[i].steps); }
	std::sort(t.begin(), t.end()); printf("%d of %d got up, in %.1f s in the middle case; %d still stood 5 s after\n", up, n, t.size() ? t[t.size() / 2] : 0., stayed); return 0;
}
