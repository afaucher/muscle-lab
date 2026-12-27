// Runs the same standing tests as trials.py, without Godot.
#include "src/muscle_body.h"
#include <chrono>
#include <cstdio>
#include <regex>
#include <functional>
using namespace std; using Eigen::VectorXd; typedef map<string, double> Pose;
static Pose squat(double k) { Pose p; for (string z : {"_r", "_l"}) { p["knee_angle" + z] = k; p["hip_flexion" + z] = k * .95; p["ankle_angle" + z] = k * .42; p["shoulder_elv" + z] = 6 + k * .8; p["elv_angle" + z] = 80; } return p; }
struct Shot { double t; bool cut; string rx; };
int main(int c, char **v) {
	mjModel *m = mj_loadModel(v[1], nullptr); if (!m) { puts("no model"); return 1; } MuscleBody::prepare(m);
	auto pose = [&](MuscleBody &s, Pose p) { VectorXd q = VectorXd::Zero(s.n); Pose r{{"shoulder_elv_r", 6}, {"shoulder_elv_l", 6}, {"elbow_flexion_r", 12}, {"elbow_flexion_l", 12}, {"hip_flexion_r", 6}, {"hip_flexion_l", 6}, {"knee_angle_r", 10}, {"knee_angle_l", 10}, {"ankle_angle_r", 5}, {"ankle_angle_l", 5}, {"pm2_flexion_r", 25}, {"pm3_flexion_r", 25}, {"pm4_flexion", 25}, {"pm5_flexion_r", 25}};
		for (string z : {"_r", "_l"}) for (string f : {"2", "3", "4", "5"}) { r["mcp" + f + "_flexion" + z] = 20; if (z == "_l") r["pm" + f + "_flexion_l"] = 25; } for (auto &k : p) r[k.first] = k.second;
		for (auto &k : r) { int i = s.jointIndex(k.first); if (i >= 0) q[i] = k.second * M_PI / 180; } for (int i = 0; i < s.n; i++) if (m->jnt_limited[s.ind[i]]) q[i] = clamp(q[i], m->jnt_range[2 * s.ind[i]] + .03, m->jnt_range[2 * s.ind[i] + 1] - .03); return q; };
	auto run = [&](const char *name, double T, vector<Shot> shots, bool sq, double hold, Eigen::Vector3d push) {
		MuscleBody s; s.init(m); VectorXd q0 = s.start(pose(s, {})), q = q0; double fell = -1, ms = 0; int k = 0;
		for (; k < T / s.dt; k++) { double t = k * s.dt, drop = 0; for (auto &h : shots) if (fabs(t - h.t) < s.dt / 2) { regex r(h.rx); for (int i = 0; i < s.nu; i++) if (regex_match(mj_id2name(m, mjOBJ_ACTUATOR, i), r)) { if (h.cut) s.health[i] = 0; else s.seized[i] = 1; } }
			if (sq) { double u = clamp((t - .5) / 1.2, 0., 1.) - clamp((t - 1.7 - hold) / 1.2, 0., 1.), f = u * u * u * (10 - 15 * u + 6 * u * u); q = pose(s, squat(10 + 45 * f)); q.head(6) = q0.head(6); for (int i = 0; i < s.n; i++) if (s.isRoot[i]) q[i] = q0[i]; drop = .16 * f; }
			if (push.norm() > 0 && fabs(t - .5) < s.dt / 2) s.pushes.push_back({s.bTorso, push, Eigen::Map<Eigen::Vector3d>(m->body_ipos + 3 * s.bTorso), .15});
			auto a = chrono::steady_clock::now(); s.tick(q, drop); ms += chrono::duration<double, milli>(chrono::steady_clock::now() - a).count();
			if (fell < 0 && (s.comerr.head<2>().norm() > .28 || s.comerr[2] < -.35 || (!sq && s.d->xpos[3 * s.bHead + 2] < .95))) { fell = t; s.active = false; } if (fell >= 0 && t > fell + 1.3) break; }
		printf("%-34s %-16s worst sway %5.1f cm  effort %4.1f%%  %.2f ms/tick\n", name, fell < 0 ? "stayed up" : (string("FELL at ") + to_string(fell).substr(0, 4) + "s").c_str(), s.worst * 100, s.a.mean() * 100, ms / k);
	};
	Eigen::Vector3d O(0, 0, 0);
	run("still", 3, {}, false, 0, O); run("squat down and up", 5, {}, true, .8, O); run("both quads out, squat", 4, {{2.2, true, "(vas|recfem).*"}}, true, 9, O); run("right quads out, squat", 4, {{2.2, true, "(vas|recfem).*_r"}}, true, 9, O); run("right calf seizes", 4, {{1, false, "(gas|soleus).*_r"}}, false, 0, O);
	for (int F : {60, 100, 150}) run(("front " + to_string(F)).c_str(), 3, {}, false, 0, {0, (double)F, 0}); for (int F : {100, 200, 300}) run(("behind " + to_string(F)).c_str(), 3, {}, false, 0, {0, -(double)F, 0}); for (int F : {100, 200}) run(("side " + to_string(F)).c_str(), 3, {}, false, 0, {(double)F, 0, 0});
}
