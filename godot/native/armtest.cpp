#include "arms.h"
#include "abilities.h"
#include <cstdio>
#include <regex>
#include <random>
using V3 = Eigen::Vector3d; using Eigen::VectorXd;
static double G_ = 0;
int main(int c, char **v) {
	mjModel *base = mj_loadModel(v[1], nullptr); MuscleBody::prepare(base); FILE *f = fopen(v[2], "r"); std::vector<double> q; double x; while (fscanf(f, "%lf", &x) == 1) q.push_back(x); VectorXd stand = Eigen::Map<VectorXd>(q.data(), q.size());
	const char *D[][3] = {{"unhurt", "", ""}, {"side shoulder torn", "DELT2", ""}, {"front+side shoulder torn", "DELT[12]", ""}, {"chest torn", "PECM.*", ""}, {"triceps torn", "TRI.*", ""}, {"biceps group torn", "(BIC|BRA|BRD).*", ""}, {"forearm torn", "(FDS|FDP|FPL|FCR|FCU|PL|EC|ED|EI|AP|SUP|PT|PQ).*", ""}, {"back torn", "(IL_|LTp|MF_|QL).*", ""}};
	const char *AN[] = {"SWIPE", "OVERHEAD", "BACKHAND", "JAB", "CLUB, 1.7 kg", "AIM a 1.15 kg gun", "AIM, both hands"}; Move MV[] = {Arms::swipe(), Arms::overhead(), Arms::backhand(), Arms::jab(), Arms::clubSwing()};
	for (int act = 0; act < 7; act++) { printf("%s\n", AN[act]);
		for (auto &t : D) { if (act > 0 && act < 4 && &t != &D[0]) break; mjModel *m = mj_copyModel(nullptr, base); MuscleBody b; b.init(m); b.start(stand); Arms a(b, m); if (getenv("NOSTEP")) b.autostep = false; if (getenv("G")) G_ = atof(getenv("G")); if (act == 4) a.take(Arms::CLUB, 0); if (act > 4) a.take(Arms::GUN, 0); for (int i = 0; i < b.nu; i++) { std::string n = mj_id2name(m, mjOBJ_ACTUATOR, i); if (*t[1] && n.size() > 2 && n.substr(n.size() - 2) != "_l" && std::regex_match(n, std::regex(t[1]))) b.health[i] = 0; } if (std::string(t[0]) == "back torn") for (int i = 0; i < b.nu; i++) if (std::regex_match(mj_id2name(m, mjOBJ_ACTUATOR, i), std::regex(t[1]))) b.health[i] = 0;
			V3 at = act > 4 ? V3(0, -4, 1.4) : V3(-.05, act == 4 ? -.75 : -.42, 1.35); double err = 0, errMax = 0, sway = 0; int ne = 0; bool up = true; for (int k = 0; k < 60; k++) b.tick(b.qr, 0); if (act < 5) a.strike(MV[act], 0, at); else a.aimAt(at, act == 6); VectorXd qt = b.qr; double dur = 0;
			for (int k = 0; k < (act > 4 ? 420 : 300); k++) { qt[a.jTwist] = b.qr[a.jTwist] + a.twist; qt[a.jLean] = b.qr[a.jLean] + a.lean; b.tick(qt, 0); a.after(); if (G_ > 0 && a.busy()) b.guard = G_; if (a.busy()) dur = k * .01; if (b.d->subtree_com[2] < .6) { up = false; b.active = false; } if (act > 4 && k > 160) { err += a.aimError; errMax = std::max(errMax, a.aimError); ne++; } }
			if (act < 5) printf("  %-26s speed %4.1f m/s  closest %4.0f cm (out of reach by %2.0f)  %s  took %.1f s, %d steps %s\n", t[0], a.topSpeed, a.nearest * 100, a.short_ * 100, a.hit ? ("HIT at " + std::to_string(a.hitSpeed).substr(0, 3) + " m/s").c_str() : "missed        ", dur, b.steps, up ? "" : "FELL"); else printf("  %-26s off target %5.1f deg on average, %5.1f worst (%.0f cm at 4 m)  %d steps %s\n", t[0], err / ne, errMax, 400 * tan(std::min(80., err / ne) * M_PI / 180), b.steps, up ? "" : "FELL"); } }
}
