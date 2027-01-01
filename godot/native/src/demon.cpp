#include "demon.h"
#include "gaitfile.h"
#include <fstream>
#include <sstream>
#include <chrono>
#include <cstring>
#include <map>
#include <array>
#include <type_traits>
#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/json.hpp>
#include <godot_cpp/classes/mesh.hpp>
#include <godot_cpp/classes/project_settings.hpp>
#include <godot_cpp/classes/rendering_server.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>
using namespace godot; using std::vector;
static Vector3 up(const double *p) { return Vector3(p[0], p[2], -p[1]); }          // simulation is z-up, Godot is y-up
static Eigen::Vector3d down(const Vector3 &p) { return {p.x, -p.z, p.y}; }
static Basis upR(const double *R) { Basis B; const int k[3] = {0, 2, 1}; const double s[3] = {1, 1, -1}; for (int i = 0; i < 3; i++) for (int j = 0; j < 3; j++) B.rows[i][j] = R[3 * k[i] + k[j]] * s[i] * s[j]; return B; }
template <class T> static bool slurp(const String &p, vector<T> &v) { PackedByteArray a = FileAccess::get_file_as_bytes(p); v.resize(a.size() / sizeof(T)); memcpy(v.data(), a.ptr(), v.size() * sizeof(T)); return !v.empty(); }
// The trained movements are read with plain C++ (the trainer shares that code), which cannot see inside a packaged game. There DemonView has written them out to the player's own folder.
static std::string mine(const std::string &at) { const std::string n = at.substr(at.find_last_of("/\\") + 1); return n == "data" ? at + "/../../gaits" : at + "/../../../coach/bodies/" + n + "/gaits"; }      // what the trainer on this PC has reached since
static std::string onDisk(const String &dir) { const String kind = dir.get_file() == String("data") ? String() : String("/") + dir.get_file(); ProjectSettings *P = ProjectSettings::get_singleton(); std::string real = P->globalize_path(dir).utf8().get_data(); return std::ifstream(real + "/run_ref.txt").good() ? real : std::string((P->globalize_path("user://movements") + kind).utf8().get_data()); }
// Triangles in bunches, each with a ball round it: what a bullet's line does not come near is passed over whole
static const int BIT = 16;
template <class F> static vector<Anatomy::Ball> balls(int many, F at) {
	vector<Anatomy::Ball> r; for (int k = 0; k < many; k += BIT) { Vector3 lo(1e9, 1e9, 1e9), hi = -lo; int e = std::min(many, k + BIT); for (int i = k; i < e; i++) for (int j = 0; j < 3; j++) { Vector3 q = at(i, j); lo = lo.min(q); hi = hi.max(q); } r.push_back({0, (lo + hi) * .5f, float((hi - lo).length() * .5f + 1e-4f)}); } return r;
}
static const Anatomy *load(const String &dir) {                          // one for each kind of body, kept for good
	static std::map<std::string, const Anatomy *> kinds; const std::string key = dir.utf8().get_data(); if (auto f = kinds.find(key); f != kinds.end()) return f->second;
	Anatomy *a = new Anatomy; PackedByteArray mb = FileAccess::get_file_as_bytes(dir + String("/demon.mjb")); if (mb.is_empty()) { UtilityFunctions::push_error("demon.mjb is missing"); return nullptr; }
	mjVFS *vfs = (mjVFS *)mju_malloc(sizeof(mjVFS)); mj_defaultVFS(vfs); mj_addBufferVFS(vfs, "demon.mjb", mb.ptr(), mb.size()); a->m = mj_loadModel("demon.mjb", vfs); mj_deleteVFS(vfs); mju_free(vfs); if (!a->m) { UtilityFunctions::push_error("demon.mjb would not load; it must match the MuJoCo version"); return nullptr; }
	MuscleBody::prepare(a->m);
	if (!slurp(dir + String("/muscle_verts.bin"), a->V) || !slurp(dir + String("/muscle_faces.bin"), a->F) || !slurp(dir + String("/muscle_skin.bin"), a->S) || !slurp(dir + String("/bone_verts.bin"), a->bV) || !slurp(dir + String("/bone_faces.bin"), a->bF)) { UtilityFunctions::push_error("anatomy files are missing"); return nullptr; }
	slurp(dir + String("/muscle_out.bin"), a->out); Dictionary D = JSON::parse_string(FileAccess::get_file_as_string(dir + String("/demon.json"))); a->info = D["parts"]; a->bones = D["bones"]; Array q = D["stand"]; for (int i = 0; i < q.size(); i++) a->stand.push_back(q[i]);
	for (int i = 0; i < a->bones.size(); i++) { Dictionary b = a->bones[i]; Array t = b["bind"], v = b["v"], f = b["f"]; a->body.push_back(b["b"]); a->bind.push_back(Transform3D(Basis(Vector3(t[0], t[4], t[8]), Vector3(t[1], t[5], t[9]), Vector3(t[2], t[6], t[10])), Vector3(t[3], t[7], t[11]))); a->bone.push_back({(int)v[0], (int)v[1], (int)f[0], (int)f[1]}); }
	for (int i = 0; i < a->info.size(); i++) {
		Dictionary e = a->info[i]; Array v = e["v"], f = e["f"], c = e["c"]; Part p; p.v0 = v[0]; p.nv = v[1]; p.f0 = f[0]; p.nf = f[1]; p.sk = e["sk"]; p.layer = e["L"]; p.orig = e["i"]; p.mirror = String(e["side"]) == String("left"); p.soft = String(e["k"]) == String("soft"); p.vol = e["vol"]; p.r = e["r"]; for (int k = 0; k < c.size(); k++) p.cables.push_back(c[k]); if (e.has("w")) { Array w = e["w"]; for (int k = 0; k < w.size(); k++) { Array x = w[k]; p.by.push_back({(int)x[0], (float)x[1]}); } }
		double s[3] = {0, 0, 0}, w[256] = {0}; for (int k = 0; k < p.nv; k++) { const float *x = &a->V[18 * (p.v0 + k)]; const uint8_t *z = &a->S[8 * (p.sk + k)]; for (int j = 0; j < 3; j++) s[j] += x[j]; for (int j = 0; j < 4; j++) w[z[j]] += z[4 + j]; }
		for (int j = 0; j < 3; j++) p.c[j] = s[j] / p.nv * (j == 0 && p.mirror ? -1 : 1); double T = 0; for (int j = 0; j < 4; j++) { int best = 0; for (int k = 1; k < 256; k++) if (w[k] > w[best]) best = k; p.cb[j] = best; p.cw[j] = w[best]; T += w[best]; w[best] = -1; } for (float &x : p.cw) x = std::max(0.f, x) / T; a->parts.push_back(p);
	}
	for (const Part &p : a->parts) { std::map<int, std::pair<Vector3, Vector3>> box; float m = p.mirror ? -1 : 1; for (int k = 0; k < p.nv; k++) { const float *v = &a->V[18 * (p.v0 + k)]; const uint8_t *s = &a->S[8 * (p.sk + k)]; Vector3 q(v[0] * m, v[1], v[2]); for (int j = 0; j < 4; j++) if (s[4 + j]) { auto f = box.find(s[j]); if (f == box.end()) box[s[j]] = {q, q}; else { f->second.first = f->second.first.min(q); f->second.second = f->second.second.max(q); } } } std::vector<Anatomy::Ball> r; for (auto &x : box) r.push_back({x.first, (x.second.first + x.second.second) * .5, (x.second.second - x.second.first).length() * .5f}); a->reach.push_back(r); }
	for (size_t i = 0; i < a->bone.size(); i++) { auto g = a->bone[i]; a->boneBits.push_back(balls(g[3], [&](int k, int j) { const float *v = &a->bV[8 * (g[0] + a->bF[3 * (g[2] + k) + j])]; return Vector3(v[0], v[1], v[2]); })); }
	for (size_t i = 0; i < a->bone.size(); i++) { auto g = a->bone[i]; Vector3 lo(1e9, 1e9, 1e9), hi = -lo; for (int k = 0; k < g[3]; k++) for (int j = 0; j < 3; j++) { const float *v = &a->bV[8 * (g[0] + a->bF[3 * (g[2] + k) + j])]; Vector3 q(v[0], v[1], v[2]); lo = lo.min(q); hi = hi.max(q); } a->boneReach.push_back({(int)i, g[3] ? (lo + hi) * .5 : Vector3(), g[3] ? (hi - lo).length() * .5f : -1}); }
	kinds[key] = a; return a;
}
static bool passes(const Vector3 &o, const Vector3 &d, const Vector3 &c, float r) { Vector3 q = c - o; float t = q.dot(d); return r >= 0 && t > -r && (q - d * t).length_squared() < r * r; }
static bool numbers(const std::string &file, double *x, int n, int least = 0) { std::ifstream f(file); std::vector<double> v; double y; while ((int)v.size() < n && f >> y) v.push_back(y); if ((int)v.size() < (least ? least : n)) return false; std::copy(v.begin(), v.end(), x); return true; }
bool Demon::setup(const String &dir) {
	A = load(dir); if (!A) return false; measureWhole(A->m, A->stand); own = mj_copyModel(nullptr, A->m); if (!own || !b.init(own)) return false; { std::string at = onDisk(dir); b.learnRun((at + "/run_ref.txt").c_str()); learn_gaits(at + "/gaits"); learn_gaits(mine(at)); } arms = new Arms(b, own); hands = {arms}; if (arms->many > 2) { for (int i = 1; i < 4; i++) hands.push_back(new Arms(b, own)); for (Arms *a : hands) a->alone = false; crew = new Crew(hands); b.extra = crew; } crawler = new Crawler(b); if (!crawler->strange.empty()) { UtilityFunctions::push_error(String("This body has a joint that crawl.cpp has no firmness for: ") + crawler->strange[0].c_str()); return false; } { std::string at = onDisk(dir); auto better = [&](const char *n, auto learn) { std::string ours = at + "/gaits/" + n, here = mine(at) + "/" + n; learn(ours); if (arrived(here) > arrived(ours)) learn(here); };      // the one trained on this PC only if it arrives more often
		better("half.txt", [&](const std::string &f) { learn_half(f); }); better("crawl.txt", [&](const std::string &f) { learn_crawl(f); }); if (arrived(at + "/gaits/crawl4.txt") > 0 && arrived(at + "/gaits/crawl4.txt") >= std::max(arrived(at + "/gaits/crawl.txt"), arrived(mine(at) + "/crawl.txt"))) learn_crawl4(at + "/gaits/crawl4.txt"); if (arrived(mine(at) + "/crawl4.txt") > std::max(arrived(at + "/gaits/crawl4.txt"), arrived(at + "/gaits/crawl.txt"))) learn_crawl4(mine(at) + "/crawl4.txt");      // on all four arms, once that gets there as often
		better("crawl1.txt", [&](const std::string &f) { learn_crawl(f, true); }); better("up.txt", [&](const std::string &f) { numbers(f, crawler->up.data(), UpGait::N, 48); }); if (std::ifstream(at + "/getup.bin").good() && !crawler->learned.load((at + "/getup.bin").c_str(), b)) { UtilityFunctions::push_error(String("getup.bin does not fit this body: ") + crawler->learned.why.c_str()); return false; } } int n = A->parts.size(); st.resize(n); hidden.assign(n, 0); inst.assign(n, RID()); holes.resize(n); cut.assign(n, Vector2(0, -1)); prev.resize(A->body.size()); cur = shown = prev; ok = true; b.touch.init(own);
	limbOf.assign(A->body.size(), 0); for (size_t i = 0; i < A->body.size(); i++) for (int k = A->body[i]; k > 0; k = own->body_parentid[k]) { std::string q = mj_id2name(own, mjOBJ_BODY, k); int l = q == "humerus_r" ? 1 : q == "humerus_l" ? 2 : q == "femur_r" ? 3 : q == "femur_l" ? 4 : q == "neck" ? 5 : q == "pelvis" || q == "sacrum" ? 6 : q == "low_humerus_r" ? 7 : q == "low_humerus_l" ? 8 : 0; if (l && (l != 6 || k == A->body[i])) { limbOf[i] = l; break; } }
	for (size_t i = 0; i < A->body.size(); i++) { std::string q = mj_id2name(own, mjOBJ_BODY, A->body[i]); if (q == "patella_r") limbOf[i] = 3; if (q == "patella_l") limbOf[i] = 4; }
	for (size_t i = 0; i < A->body.size(); i++) { std::string q = mj_id2name(own, mjOBJ_BODY, A->body[i]); if (q == "neck") bNeck = i; if (q == "head") bSkull = i; } int bTr = -1; for (size_t i = 0; i < A->body.size(); i++) if (A->body[i] == b.bTorso) bTr = i;
	for (int i = 0; i < n; i++) { const Part &p = A->parts[i]; float h_ = 0, o_ = 0; for (int k = 0; k < 4; k++) { if (p.cb[k] == bSkull) h_ += p.cw[k]; else o_ += p.cw[k]; } if (h_ > .08 && o_ > .2 && bTr >= 0) neckParts.push_back(i); }
	 reset(); th = std::thread(&Demon::loop, this); return true;
}
Demon::~Demon() { if (th.joinable()) { { std::lock_guard<std::mutex> l(mu); quit = true; } cv.notify_all(); th.join(); } for (Arms *a : hands) delete a; delete crew; delete crawler; mj_deleteModel(own); }
static const char *INJURY[][3] = {{"quads", "recfem_ vasint_ vaslat_ vasmed_", ""}, {"glutes", "glmed1_ glmed2_ glmed3_ glmin1_ glmin2_ glmin3_", ""}, {"hamstrings", "bflh_ semimem_ semiten_", ""}, {"shin", "tibant_ edl_ ehl_", ""}, {"calf", "soleus_ gasmed_ gaslat_", "alone"}}; // worst first. "alone": manageable without a gait of its own
void Demon::learn_gaits(const std::string &dir) {                                   // the trainer's files. Each says how often it arrived; the better one wins, wherever it came from
	for (const char *n : {"quads_r", "glutes_r", "hamstrings_seized_r", "shin_r", "thigh_all_r", "leg_dead_r", "both_quads", "usual", "rush"}) { std::string f = dir + "/" + n + ".txt", l; Gait g; if (!loadGait(f.c_str(), g)) continue; std::ifstream z(f); int got = 0, of = 0, n0 = 0; while (std::getline(z, l)) { sscanf(l.c_str(), "n %d", &n0); sscanf(l.c_str(), "arrived %d of %d", &got, &of); } double r = of ? (double)got / of : 0; if (n0 < 51 || of < 20 || r <= rate[n] || r < .1) continue; gaits[n] = g; rate[n] = r; if (std::string(n) == "usual") { usual = base = g; } }
	{ std::ifstream z(dir + "/stop.txt"); std::string l, k, t; std::vector<std::string> nm; StopGait g; double x[StopGait::N]; g.get(x); int got = 0, of = 0, seen_ = 0; while (std::getline(z, l)) { sscanf(l.c_str(), "arrived %d of %d", &got, &of); std::istringstream s(l); s >> k; if (k == "names") while (s >> t) nm.push_back(t); if (k == "best") for (auto &n : nm) { double v; s >> v; for (int q = 0; q < StopGait::N; q++) if (n == stopInfo[q].name) { x[q] = v; seen_++; } } }
		double r = of ? (double)got / of : 0; if (seen_ == StopGait::N && of >= 16 && r >= .5 && r > rate["stop"]) { rate["stop"] = r; b.setStop(x); } }      // coming to a stand out of a run
	for (const char *which : {"/run.txt", "/run_copy.txt"}) { std::ifstream z(dir + which); std::string l, k, t; std::vector<std::string> nm; RunGait g; int got = 0, of = 0, seen_ = 0; double quick_ = 0, fin_ = 0; while (std::getline(z, l)) { sscanf(l.c_str(), "finishes %lf", &fin_); sscanf(l.c_str(), "arrived %d of %d", &got, &of); sscanf(l.c_str(), "speed %lf", &quick_); std::istringstream s(l); s >> k; if (k == "names") while (s >> t) nm.push_back(t); if (k == "best") for (auto &x : nm) { double v; s >> v; for (int q = 0; q < RunGait::N; q++) if (x == strideInfo[q].name) { g.data()[q] = v; seen_++; } } }
		if (which[4] == '.') g.copyLegs = g.copyArms = g.copyTrunk = 0;                    // it was trained without the recorded stride
		double r = fin_ * quick_; if (seen_ >= 37 && of >= 20 && fin_ >= .5 && quick_ >= 1.35 && r > rate["run"]) { rate["run"] = r; runs = g; canRun = true; } }   // clearly quicker than hurrying, and on its feet more often than not. The trainer goes on asking for 1.6 m/s and more
}
void Demon::learn_half(const std::string &file) { const int R = RollGait::N, G = CrawlGait::N; std::vector<double> x(R + G + 1); if (!numbers(file, x.data(), R + G + 1)) return; std::copy(x.begin(), x.begin() + R, crawler->halfRoll.data()); std::copy(x.begin() + R, x.begin() + R + G, crawler->halfCrawl.data()); crawler->halfApart = x[R + G]; crawler->knowsHalf = true; }
void Demon::learn_crawl4(const std::string &file) { const int R = RollGait::N, G = CrawlGait::N, L = LowCrawl::N; std::vector<double> x(R + G + L); if (!crawler->lowPair() || !numbers(file, x.data(), R + G + L)) return; std::copy(x.begin(), x.begin() + R, crawler->r.data()); std::copy(x.begin() + R, x.begin() + R + G, crawler->g.data()); std::copy(x.begin() + R + G, x.end(), crawler->lowCrawl.data()); crawler->lowOwn = true; }
void Demon::learn_crawl(const std::string &file, bool one) { const int R = RollGait::N, G = CrawlGait::N; std::vector<double> x(R + G); if (!numbers(file, x.data(), R + G)) return; if (!one) std::copy(x.begin(), x.begin() + R, crawler->r.data()); std::copy(x.begin() + R, x.end(), one ? crawler->oneArm.data() : crawler->g.data()); }
void Demon::limp_gait() {                                                           // how it walks to spare a bad leg
	double lost[2][5]; for (int k = 0; k < 2; k++) for (int i = 0; i < 5; i++) { std::istringstream z(INJURY[i][1]); std::string n; double have = 0, all = 0; while (z >> n) { int c = mj_name2id(own, mjOBJ_ACTUATOR, (n + (k ? "l" : "r")).c_str()); if (c < 0) continue; double f = own->actuator_gainprm[mjNGAIN * c + 2]; f = f > 0 ? f : 1; all += f; have += f * (b.seized[c] > 0 ? 0 : b.health[c]); } lost[k][i] = all > 0 ? 1 - have / all : 0; }
	auto locked = [&](int k) { for (const char *n : {"bflh_", "semimem_", "semiten_"}) { int c = mj_name2id(own, mjOBJ_ACTUATOR, (std::string(n) + (k ? "l" : "r")).c_str()); if (c >= 0 && b.seized[c] > 0) return true; } return false; };
	Gait g = base; limping = ""; lame = false; auto use = [&](const char *name, const char *say, int k) { auto f = gaits.find(name); if (f == gaits.end()) return false; g = f->second; limping = say; if (k) for (int j = 0; j + 1 < Gait::N; j++) { std::string a = gaitInfo[j].name, c = gaitInfo[j + 1].name; if (a.size() > 2 && a.substr(a.size() - 2) == "_r" && c.substr(c.size() - 2) == "_l") std::swap(g.data()[j], g.data()[j + 1]); } return true; };
	bool Q[2], G_[2], H[2], S_[2], C[2]; for (int k = 0; k < 2; k++) { Q[k] = lost[k][0] > .6; G_[k] = lost[k][1] > .6; H[k] = lost[k][2] > .6; S_[k] = lost[k][3] > .6; C[k] = lost[k][4] > .6; }
	if (Q[0] && Q[1]) lame = !use("both_quads", "quads", 0);
	else for (int k = 0; k < 2 && limping.empty() && !lame; k++) {
		if (Q[k] && H[k] && G_[k] && C[k]) lame = !use("leg_dead_r", "leg", k); else if (Q[k] && H[k]) lame = !use("thigh_all_r", "thigh", k); else if (Q[k]) lame = !use("quads_r", "quads", k);
		else if (H[k] && locked(k)) lame = !use("hamstrings_seized_r", "hamstrings", k); else if (G_[k]) lame = !use("glutes_r", "glutes", k); else if (S_[k]) lame = !use("shin_r", "shin", k); }   // a dead calf or torn hamstrings: the usual walk copes
	for (int k = 0; k < 2; k++) if (limping != "calf" && lost[k][4] > .05) g.toePress[k] -= .03 * lost[k][4];                                          // a dead calf can't hold the front of the foot down: keep the weight off the toes
	b.gait = g; b.wantRun = runs_ && limping.empty() && !lame && std::min(can.leg[0], can.leg[1]) > .75; crawler->legs = std::max(can.leg[0], can.leg[1]); crawler->only = can.reach[0] < .2 && can.reach[1] > .3 ? 1 : can.reach[1] < .2 && can.reach[0] > .3 ? 0 : -1;               // one arm left: it steers by bending, never by resting that arm
}
void Demon::loop() { std::unique_lock<std::mutex> l(mu); for (;;) { cv.wait(l, [&] { return want > 0 || quit; }); if (quit) return; int n = want; want = 0; busy = true; l.unlock(); auto t = std::chrono::steady_clock::now(); if (wantReset) { wantReset = false; resetNow(); n = 0; } for (int i = 0; i < n; i++) { tickOnce(); if (recheck && checking < 0) { recheck = false; checking = 0; } if (checking >= 0 && measureSome(b, checking, partly, can)) limp_gait(); } double e = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t).count() / std::max(1, n); l.lock(); if (n) ms = ms * .95 + e * .05; busy = false; cv.notify_all(); } }
void Demon::advance(int n) { if (!ok || n < 1) return; { std::lock_guard<std::mutex> l(mu); want = n; fresh = false; } cv.notify_all(); }
void Demon::sync() { std::unique_lock<std::mutex> l(mu); cv.wait(l, [&] { return !busy && want == 0; }); }
void Demon::grab(vector<Transform3D> &t) { for (size_t i = 0; i < A->body.size(); i++) { int k = A->body[i]; t[i] = Transform3D(upR(b.d->xmat + 9 * k), up(b.d->xpos + 3 * k)); } turnHead(t); }
void Demon::set_solids(const Array &a) { b.touch.solids.clear(); for (int i = 0; i < a.size(); i++) { Dictionary q = a[i]; Transform3D x = q["x"]; Vector3 h = q["half"]; Solid s; s.at = down(x.origin); s.half = Eigen::Vector3d(h.x, h.z, h.y); s.round = q["round"]; for (int c = 0; c < 3; c++) { Vector3 e; e[c == 0 ? 0 : c == 1 ? 2 : 1] = c == 1 ? -1 : 1; s.R.col(c) = down(x.basis.xform(e)); } b.touch.solids.push_back(s); } }
bool Demon::knows(const String &g) const { return g == String("run") ? canRun : g == String("stop") ? b.canStop : gaits.count(g.utf8().get_data()) > 0; }
Dictionary Demon::touching() const { Dictionary r; r["itself"] = b.touch.hardest; r["wall"] = b.touch.wall; r["head"] = Vector3(ang[0], ang[1], ang[2]); r["neck"] = necks; return r; }
void Demon::look_at_point(const Vector3 &at, double e) { lookAt = down(at); eager = e; }
// The simulated neck is stiff, so the head's turn is worked out here: it is pulled round towards you by whatever neck muscle is left, and hangs where there isn't enough.
void Demon::aimHead() {
	{ double h_ = 0, a_ = 1e-9; for (int i : neckParts) { h_ += A->parts[i].vol * st[i].health; a_ += A->parts[i].vol; } necks = neckParts.empty() ? 1 : h_ / a_; }
	Eigen::Map<const Eigen::Matrix<double, 3, 3, Eigen::RowMajor>> R(b.d->xmat + 9 * b.bTorso); Eigen::Map<const Eigen::Vector3d> o(b.d->xpos + 3 * b.bTorso); Eigen::Vector3d head = o + R * Eigen::Vector3d(.02, .58, 0), v = R.transpose() * (lookAt - head), g = R.transpose() * Eigen::Vector3d(0, 0, -1);
	auto cl = [](double x, double a, double b_) { return std::min(std::max(x, a), b_); }; double pull = cl((necks - .12) / .4, 0, 1) * (b.active || crawler->what != Crawler::OFF ? 1. : .45) * cl(eager, 0, 1), clear = cl((head[2] - .13) / .25, 0, 1);
	double yaw = atan2(-v[2], v[0]), pitch = atan2(v[1], hypot(v[0], v[2])); if (fabs(yaw) > 1.9) pitch *= .4;                    // behind it: turn as far as it goes
	Eigen::Vector3d want(cl(yaw, -1.15, 1.15), cl(pitch, -.65, 1.05), .18 * cl(yaw, -1, 1)), hang(0, cl(-.8 * (g[0] + .35), -.75, .7) * clear, cl(.7 * g[2], -.6, .6) * clear), to = hang + (want - hang) * pull + lollTo;
	double w = (5.5 + 5.5 * pull) * (1 - .5 * slack), damp = (pull > .3 ? 1.7 : 1.0) * (1 - .55 * slack); for (int i = 0; i < 3; i++) { angV[i] += b.dt * (w * w * (to[i] - ang[i]) - damp * w * angV[i]); angV[i] = cl(angV[i], -7, 7); ang[i] += b.dt * angV[i]; }
}
void Demon::turnHead(vector<Transform3D> &t) {
	if (bSkull < 0) return; Eigen::Map<const Eigen::Matrix<double, 3, 3, Eigen::RowMajor>> R(b.d->xmat + 9 * b.bTorso); auto rot = [&](double s) { return (Eigen::AngleAxisd(ang[0] * s, Eigen::Vector3d::UnitY()) * Eigen::AngleAxisd(ang[1] * s, Eigen::Vector3d::UnitZ()) * Eigen::AngleAxisd(ang[2] * s, Eigen::Vector3d::UnitX())).toRotationMatrix(); };
	auto world = [&](const Eigen::Matrix3d &q) { Eigen::Matrix<double, 3, 3, Eigen::RowMajor> w = R * q * R.transpose(); return upR(w.data()); }; auto spot = [&](double x, double y) { Eigen::Vector3d p = Eigen::Map<const Eigen::Vector3d>(b.d->xpos + 3 * b.bTorso) + R * Eigen::Vector3d(x, y, 0); return up(p.data()); };
	Vector3 low = spot(-.035, .40), top = spot(-.01, .50); Basis n = world(rot(.45)), h = world(rot(1)); Vector3 top2 = low + n.xform(top - low);
	if (bNeck >= 0) t[bNeck] = Transform3D(n * t[bNeck].basis, low + n.xform(t[bNeck].origin - low)); t[bSkull] = Transform3D(h * t[bSkull].basis, top2 + h.xform(t[bSkull].origin - top));
}
void Demon::reset_soon() { if (!ok) return; sync(); { std::lock_guard<std::mutex> l(mu); want = 1; wantReset = true; } cv.notify_all(); }      // on its own thread, while nobody is looking
void Demon::reset() { sync(); if (!fresh) resetNow(); }
void Demon::resetNow() {
	whole_again(); home = Eigen::Map<const Eigen::VectorXd>(A->stand.data(), A->stand.size()); for (Arms *a : hands) { a->rest(); a->drop(); } arms = hands[0]; crawler->stop(); b.stop(); b.tremor = 0; b.wish.setZero(); mj_resetData(own, b.d); b.health.setOnes(); carry.assign(b.nu, 1.); b.stun.setZero(); b.reel.setZero(); ang.setZero(); angV.setZero(); b.seized.setZero(); home = b.start(home); target = home; drop = 0; fell = -1; ticks = 0; for (State &s : st) s = State(); for (auto &h : holes) h.clear(); for (Vector2 &c : cut) c = Vector2(0, -1);
	grab(cur); prev = cur; shown = cur; can = unhurt(b); recheck = false; checking = -1; limping = ""; lame = false; limp_gait(); fresh = true; len0.resize(b.nu); for (int i = 0; i < b.nu; i++) len0[i] = b.d->actuator_length[i];
}
void Demon::set_pose(const Dictionary &q, double lower) {
	target = home; Array k = q.keys(); for (int i = 0; i < k.size(); i++) { int j = b.jointIndex(String(k[i]).utf8().get_data()); if (j < 0 || b.isRoot[j]) continue; int J = b.ind[j]; double v = (double)q[k[i]] * M_PI / 180; if (own->jnt_limited[J]) v = std::min(std::max(v, A->m->jnt_range[2 * J] + .03), A->m->jnt_range[2 * J + 1] - .03); target[j] = v; } drop = lower;
}
void Demon::tickOnce() {
	aimHead(); b.touch.trunkToo = crawler->what == Crawler::OFF; prev = cur; if (crawler->what != Crawler::OFF && (!b.active || crawler->what == Crawler::RISE)) { if (crawler->what == Crawler::SHOOT) { crawler->gunArm = arms->point(proneAt); crawler->gunSide = arms->armed; } else arms->t = -1; if (crawler->what == Crawler::GRAB) { Eigen::Vector2d w = crawler->atSpot ? crawler->reachFor : crawler->goal; crawler->grabArm = arms->handTo(crawler->arm, Eigen::Vector3d(w[0], w[1], .07)); } crawler->tick(); if (crawler->stood) { crawler->stood = false; crawler->stop(); b.active = true; fell = -1; ups++; for (Arms *a : hands) a->rest(); arms->t = 0; } } else { Eigen::VectorXd q = target; for (Arms *a : hands) if (a->busy()) { q[a->jTwist] += a->twist; q[a->jLean] += a->lean; } b.tick(q, b.going || b.mode != MuscleBody::STAND ? 0 : drop); } for (Arms *a : hands) a->after(); ticks++; grab(cur); double t = ticks * b.dt;
	if (autofall && b.active && crawler->what == Crawler::OFF && (b.down() || b.d->xpos[3 * b.bHead + 2] < .9)) { b.active = false; fell = t; for (Arms *a : hands) a->rest(); }
	const float h = b.dt;
	for (size_t i = 0; i < st.size(); i++) {
		const Part &p = A->parts[i]; State &s = st[i]; double a = 0, g = 0; for (int c : p.cables) { a += b.d->act[c]; g += len0[c] / std::max(.02, b.d->actuator_length[c]); } int n = std::max<size_t>(1, p.cables.size()); a = a / n * s.health; if (s.seized > 0) a = 1; s.act += (a - s.act) * .25;
		if (p.cables.size()) s.bulge = p.r * (.9 * (sqrt(std::min(1.8, g / n)) - 1) + .07 * a + .10 * s.seized);
		Vector3 at, c(p.c[0], p.c[1], p.c[2]); for (int k = 0; k < 4; k++) if (p.cw[k] > 0) at += p.cw[k] * cur[p.cb[k]].xform(A->bind[p.cb[k]].xform(c)); if (s.first) { s.at = at; s.vel = Vector3(); s.first = false; }
		Vector3 v = (at - s.at) / h, acc = (v - s.vel) / h; s.at = at; s.vel = v; if (acc.length() > 150) acc = acc.normalized() * 150;     // loose flesh lags behind its bones, less when tensed
		float w = 6.283f * (4.5f + 7.f * (float)a), lim = .22f * p.r; s.v += h * (-w * w * s.x - 2 * .2f * w * s.v - acc); s.x += h * s.v; if (cut[i].y >= 0) s.cutAge += h; float L = s.x.length(); if (L > lim) { s.x *= lim / L; s.v *= .7f; }
	}
}
Array Demon::parts() const { return A ? A->info : Array(); } Array Demon::bones() const { return A ? A->bones : Array(); }
Transform3D Demon::bind(int i) const { return A->bind[i]; } Transform3D Demon::bone_pose(int i) const { return shown[i]; }
Array Demon::part_mesh(int i) const {
	const Part &p = A->parts[i]; int n = p.nv; float m = p.mirror ? -1 : 1; PackedVector3Array P, N; PackedColorArray C; PackedFloat32Array T, c0, c1, c2, W; PackedInt32Array B, I; P.resize(n); N.resize(n); C.resize(n); for (auto *a : {&T, &c0, &c1, &c2, &W}) a->resize(4 * n); B.resize(4 * n); I.resize(3 * p.nf);
	float seed = fmodf((p.orig < 0 ? i : p.orig) * .61803f, 1.f), *t = T.ptrw(), *x0 = c0.ptrw(), *x1 = c1.ptrw(), *x2 = c2.ptrw(), *w = W.ptrw(); int32_t *bo = B.ptrw(); Vector3 *pp = P.ptrw(), *nn = N.ptrw(); Color *cc = C.ptrw();
	for (int k = 0; k < n; k++) {
		const float *v = &A->V[18 * (p.v0 + k)]; const uint8_t *s = &A->S[8 * (p.sk + k)]; pp[k] = Vector3(v[0] * m, v[1], v[2]); nn[k] = Vector3(v[3] * m, v[4], v[5]); float ao = floorf(v[17]); cc[k] = Color((v[17] - ao) / .99f, ao / 255.f, 0);
		float a0[4] = {v[6] * m, v[7], v[8], v[9] * m}, a1[4] = {v[10] * m, v[11], v[12], v[13] * m}, a2[4] = {v[14], v[15], v[16], std::min(seed, .999f) + 127 + (A->out.empty() ? 120 : A->out[p.v0 + k])};   // whole part: which way is out from here, for swelling
		for (int j = 0; j < 4; j++) { x0[4 * k + j] = a0[j]; x1[4 * k + j] = a1[j]; x2[4 * k + j] = a2[j]; t[4 * k + j] = j < 3 ? a0[j] : 1; bo[4 * k + j] = s[j]; w[4 * k + j] = s[4 + j] / 255.f; }
	}
	int32_t *ix = I.ptrw(); for (int k = 0; k < p.nf; k++) { const uint32_t *f = &A->F[3 * (p.f0 + k)]; ix[3 * k] = f[0]; ix[3 * k + 1] = f[p.mirror ? 1 : 2]; ix[3 * k + 2] = f[p.mirror ? 2 : 1]; }
	PackedVector2Array U; U.resize(n); for (int k = 0; k < n; k++) { const uint8_t *s = &A->S[8 * (p.sk + k)]; int top = 0; for (int j = 1; j < 4; j++) if (s[4 + j] > s[4 + top]) top = j; U.set(k, Vector2(0, limbOf[s[top]])); }
	Array a; a.resize(Mesh::ARRAY_MAX); a[Mesh::ARRAY_TEX_UV] = U; a[Mesh::ARRAY_VERTEX] = P; a[Mesh::ARRAY_NORMAL] = N; a[Mesh::ARRAY_TANGENT] = T; a[Mesh::ARRAY_COLOR] = C; a[Mesh::ARRAY_CUSTOM0] = c0; a[Mesh::ARRAY_CUSTOM1] = c1; a[Mesh::ARRAY_CUSTOM2] = c2; a[Mesh::ARRAY_BONES] = B; a[Mesh::ARRAY_WEIGHTS] = W; a[Mesh::ARRAY_INDEX] = I; return a;
}
Array Demon::merged_mesh(const PackedInt32Array &ids) const {                        // many parts as one mesh; UV.x says which part each point belongs to
	Array out; out.resize(Mesh::ARRAY_MAX); PackedVector3Array P, N; PackedColorArray C; PackedVector2Array U; PackedFloat32Array T, c0, c1, c2, W; PackedInt32Array B, I;
	for (int k = 0; k < ids.size(); k++) {
		Array a = part_mesh(ids[k]); int off = P.size(); PackedVector3Array p = a[Mesh::ARRAY_VERTEX]; int n = p.size(); P.append_array(p); N.append_array(a[Mesh::ARRAY_NORMAL]); C.append_array(a[Mesh::ARRAY_COLOR]); T.append_array(a[Mesh::ARRAY_TANGENT]); c0.append_array(a[Mesh::ARRAY_CUSTOM0]); c1.append_array(a[Mesh::ARRAY_CUSTOM1]); c2.append_array(a[Mesh::ARRAY_CUSTOM2]); W.append_array(a[Mesh::ARRAY_WEIGHTS]); B.append_array(a[Mesh::ARRAY_BONES]);
		PackedVector2Array u = a[Mesh::ARRAY_TEX_UV]; for (int j = 0; j < n; j++) u.set(j, Vector2(ids[k], u[j].y)); U.append_array(u); PackedInt32Array ix = a[Mesh::ARRAY_INDEX]; int32_t *w = ix.ptrw(); for (int j = 0; j < ix.size(); j++) w[j] += off; I.append_array(ix);
	}
	out[Mesh::ARRAY_VERTEX] = P; out[Mesh::ARRAY_NORMAL] = N; out[Mesh::ARRAY_TANGENT] = T; out[Mesh::ARRAY_COLOR] = C; out[Mesh::ARRAY_TEX_UV] = U; out[Mesh::ARRAY_CUSTOM0] = c0; out[Mesh::ARRAY_CUSTOM1] = c1; out[Mesh::ARRAY_CUSTOM2] = c2; out[Mesh::ARRAY_BONES] = B; out[Mesh::ARRAY_WEIGHTS] = W; out[Mesh::ARRAY_INDEX] = I; return out;
}
Array Demon::merged_bones() const {                                                  // the whole skeleton as one mesh; CUSTOM0 = rest position, CUSTOM1 and 2 = tangent and normal at rest
	int nv = A->bV.size() / 8, nf = A->bF.size() / 3; PackedVector3Array P, N; PackedColorArray C; PackedInt32Array I, B; PackedFloat32Array T, W, c0, c1, c2; P.resize(nv); N.resize(nv); C.resize(nv); B.resize(4 * nv); I.resize(3 * nf); for (auto *a : {&T, &W, &c0, &c1, &c2}) a->resize(4 * nv);
	B.fill(0); W.fill(0); float *t = T.ptrw(), *w = W.ptrw(), *x0 = c0.ptrw(), *x1 = c1.ptrw(), *x2 = c2.ptrw(); int32_t *bo = B.ptrw(), *ix = I.ptrw(); Vector3 *pp = P.ptrw(), *nn = N.ptrw(); Color *cc = C.ptrw();
	for (size_t i = 0; i < A->bone.size(); i++) {
		auto g = A->bone[i]; for (int k = g[0]; k < g[0] + g[1]; k++) { const float *v = &A->bV[8 * k]; Vector3 n = Vector3(v[3], v[4], v[5]).normalized(), a = n.cross(fabs(n.x) < .7 ? Vector3(1, 0, 0) : Vector3(0, 1, 0)).normalized(); pp[k] = Vector3(v[0], v[1], v[2]); nn[k] = n; cc[k] = Color(v[6], v[7], 0); bo[4 * k] = i; w[4 * k] = 1; float q[4] = {(float)a.x, (float)a.y, (float)a.z, 1}, p[4] = {v[0], v[1], v[2], 0}, m[4] = {(float)n.x, (float)n.y, (float)n.z, 0}; for (int j = 0; j < 4; j++) { t[4 * k + j] = x1[4 * k + j] = q[j]; x0[4 * k + j] = p[j]; x2[4 * k + j] = m[j]; } }
		for (int k = g[2]; k < g[2] + g[3]; k++) { const uint32_t *f = &A->bF[3 * k]; ix[3 * k] = f[0] + g[0]; ix[3 * k + 1] = f[2] + g[0]; ix[3 * k + 2] = f[1] + g[0]; }
	}
	PackedVector2Array U; U.resize(nv); for (size_t i = 0; i < A->bone.size(); i++) for (int k = A->bone[i][0]; k < A->bone[i][0] + A->bone[i][1]; k++) U.set(k, Vector2(0, limbOf[i]));
	Array a; a.resize(Mesh::ARRAY_MAX); a[Mesh::ARRAY_TEX_UV] = U; a[Mesh::ARRAY_VERTEX] = P; a[Mesh::ARRAY_NORMAL] = N; a[Mesh::ARRAY_TANGENT] = T; a[Mesh::ARRAY_COLOR] = C; a[Mesh::ARRAY_CUSTOM0] = c0; a[Mesh::ARRAY_CUSTOM1] = c1; a[Mesh::ARRAY_CUSTOM2] = c2; a[Mesh::ARRAY_BONES] = B; a[Mesh::ARRAY_WEIGHTS] = W; a[Mesh::ARRAY_INDEX] = I; return a;
}
// Muscles that touch swell and sway together, or they would push through each other. zz/ride.py in the notes measures it: 10% of the skin popping in and out alone, 2.6% like this
void Demon::together() {
	size_t n = st.size(); std::vector<Vector4> own_(n), a(n), b_(n); for (size_t i = 0; i < n; i++) a[i] = own_[i] = Vector4(st[i].x.x, st[i].x.y, st[i].x.z, st[i].bulge);
	for (int it = 0; it < 6; it++) { for (size_t i = 0; i < n; i++) { const auto &by = A->parts[i].by; if (by.empty()) { b_[i] = own_[i]; continue; } Vector4 q = a[i] * .35f; for (auto &w : by) q += a[w.first] * (.65f * w.second); b_[i] = q; } std::swap(a, b_); }
	for (size_t i = 0; i < n; i++) st[i].drive = a[i];
}
PackedByteArray Demon::state_bytes(bool glow) const { const_cast<Demon *>(this)->together();                                // the merged mesh's texture: two rows of four floats per part
	int n = st.size(); PackedByteArray b; b.resize(n * 32); float *f = (float *)b.ptrw(); for (int i = 0; i < n; i++) { const State &s = st[i]; float *q = f + 4 * i, *r = f + 4 * (n + i); q[0] = s.drive.x; q[1] = s.drive.y; q[2] = s.drive.z; q[3] = s.drive.w; r[0] = glow ? s.act : 0; r[1] = s.seized; r[2] = hidden[i] || inst[i].is_valid(); r[3] = 0; } return b;
}
void Demon::set_instance(int i, const RID &r) { inst[i] = r; st[i].sent = Vector4(9, 9, 9, 9); st[i].shownAct = -1; }
// the body as a handful of balls, for bumping into others. scripts/crowd.gd has their sizes
static const char *LUMP[] = {"torso", "pelvis", "head", "humerus_r", "humerus_l", "ulna_r", "ulna_l", "femur_r", "femur_l", "tibia_r", "tibia_l"};
PackedVector3Array Demon::lumps() const { PackedVector3Array r; for (const char *n : LUMP) { int k = mj_name2id(own, mjOBJ_BODY, n); r.push_back(k < 0 ? Vector3() : up(b.d->xipos + 3 * k)); } return r; }
void Demon::press(int i, const Vector3 &f, double secs) { int k = mj_name2id(own, mjOBJ_BODY, LUMP[i]); if (k >= 0) b.pushes.push_back({k, Eigen::Vector3d(f.x, -f.z, f.y), Eigen::Vector3d::Zero(), secs}); }
Vector3 Demon::bone_middle(int i) const { auto g = A->bone[i]; Vector3 lo(1e9, 1e9, 1e9), hi = -lo; for (int k = g[0]; k < g[0] + g[1]; k++) { Vector3 q(A->bV[8 * k], A->bV[8 * k + 1], A->bV[8 * k + 2]); lo = lo.min(q); hi = hi.max(q); } return (shown[i] * A->bind[i]).xform((lo + hi) * .5f); }
void Demon::show_on(Skeleton3D *sk, double al) { for (size_t i = 0; i < cur.size(); i++) { shown[i] = Transform3D(Basis(prev[i].basis.get_quaternion().slerp(cur[i].basis.get_quaternion(), al)), prev[i].origin.lerp(cur[i].origin, al)); if (sk) sk->set_bone_global_pose(i, shown[i]); } }
void Demon::push_state(double wob, bool glow) {
	RenderingServer *R_ = RenderingServer::get_singleton(), *R = R_; static const StringName D("drive"), Ac("activation"), Se("seized"), W0("wound"), W1("wound_2"), W2("wound_3"), Te("tear");
	for (size_t i = 0; i < inst.size(); i++) { State &s = st[i]; if (!inst[i].is_valid()) continue; Vector4 d(s.drive.x * wob, s.drive.y * wob, s.drive.z * wob, s.drive.w); if ((d - s.sent).length() > 5e-5) { s.sent = d; R->instance_geometry_set_shader_parameter(inst[i], D, d); } if (cut[i].y >= 0 && s.cutAge < 1.5) { float R = std::min(.032, .012 + .5 * A->parts[i].r), g = 1 - exp(-s.cutAge / .07) * cos(s.cutAge * 22); R_->instance_geometry_set_shader_parameter(inst[i], Te, Vector3(cut[i].x, cut[i].y, R * g)); } double a = glow ? s.act : 0; if (fabs(a - s.shownAct) > .004) { s.shownAct = a; R->instance_geometry_set_shader_parameter(inst[i], Ac, a); } }
}
static bool tri(const Vector3 &o, const Vector3 &d, const Vector3 &a, const Vector3 &e1, const Vector3 &e2, float &t, float &u, float &v) { Vector3 p = d.cross(e2); float k = e1.dot(p); if (fabsf(k) < 1e-12f) return false; k = 1 / k; Vector3 s = o - a; u = s.dot(p) * k; if (u < 0 || u > 1) return false; Vector3 q = s.cross(e1); v = d.dot(q) * k; if (v < 0 || u + v > 1) return false; t = e2.dot(q) * k; return t > 1e-4f; }
// ---- limbs coming off
// 6 = everything below the waist: the hips and legs, and the trunk past the cut. The spine sticks out a little further than the flesh
static const float STUB = .06f;
bool Demon::off(int limb, const Vector3 &rest, bool bone) const { for (const Lost &l : lost) { if (l.limb == 6 ? (limb == 0 || limb == 3 || limb == 4 || limb == 6) && ((bone && limb == 6) || (rest - l.at).dot(l.dir) > (bone ? STUB : 0.f)) : l.limb == limb && (rest - l.at).dot(l.dir) > 0) return true; } return false; }
// At this place on a limb bone: which limb it is, which way its tip lies, and how much of the flesh passing there is torn (by thickness)
Dictionary Demon::level(int bone, const Vector3 &rest) const {
	Dictionary r; int limb = limbOf[bone]; if (limb == 6) limb = 0; r["limb"] = limb; if (!limb) return r; auto origin = [&](const char *n) { int k = mj_name2id(own, mjOBJ_BODY, n); for (size_t i = 0; i < A->body.size(); i++) if (A->body[i] == k) return A->bind[i].affine_inverse().origin; return Vector3(); };
	std::string n = mj_id2name(own, mjOBJ_BODY, A->body[bone]), z = limb % 2 ? "_r" : "_l", low = limb > 6 ? "low_" : ""; n = n.substr(low.size()); Vector3 a, c;
	if (limb == 5) { a = origin("neck"); c = origin("head"); a.y = c.y - .1; a.z = c.z; } else if (limb < 3 || limb > 6) { bool up_ = n[0] == 'h'; a = origin((low + (up_ ? "humerus" : "ulna") + z).c_str()); c = origin((low + (up_ ? "ulna" : "thirdmc") + z).c_str()); } else { bool up_ = n[0] == 'f' || n[0] == 'p'; a = origin(((up_ ? "femur" : "tibia") + z).c_str()); c = origin(((up_ ? "tibia" : "talus") + z).c_str()); }
	Vector3 dir = (c - a).normalized(); double all = 0, torn = 0; for (size_t i = 0; i < A->parts.size(); i++) { const Part &p = A->parts[i]; if (p.cables.empty() && p.vol <= 0) continue; float m = p.mirror ? -1 : 1; double lo = 1e9, hi = -1e9; for (int k = 0; k < p.nv; k += 3) { const uint8_t *s = &A->S[8 * (p.sk + k)]; int top = 0; for (int j = 1; j < 4; j++) if (s[4 + j] > s[4 + top]) top = j; if (limbOf[s[top]] != limb) continue; const float *v = &A->V[18 * (p.v0 + k)]; double d = (Vector3(v[0] * m, v[1], v[2]) - rest).dot(dir); lo = std::min(lo, d); hi = std::max(hi, d); } if (lo < 0 && hi > 0) { double w = p.r * p.r; all += w; torn += w * (1 - st[i].health); } }
	r["dir"] = dir; r["torn"] = all > 0 ? torn / all : 1.; r["from"] = a; r["to"] = c; return r;
}
// It is off: no weight, no contact, no strength past the cut
void Demon::sever(int bone, const Vector3 &rest, const Vector3 &dir) {
	int limb = limbOf[bone]; if (!limb || limb == 6) return; lost.push_back({limb, rest, dir}); int top = A->body[bone]; std::vector<char> gone(own->nbody, 0); gone[top] = 1; for (int k = 1; k < own->nbody; k++) if (gone[own->body_parentid[k]]) gone[k] = 1; if (limb == 5) std::fill(gone.begin(), gone.end(), 0);
	for (int k = 1; k < own->nbody; k++) if (gone[k]) { double f = k == top ? .4 : .03; own->body_mass[k] *= f; for (int j = 0; j < 3; j++) own->body_inertia[3 * k + j] *= std::max(f, .1); }
	for (int g = 0; g < own->ngeom; g++) if (gone[own->geom_bodyid[g]] && own->geom_bodyid[g] != top) own->geom_contype[g] = own->geom_conaffinity[g] = 0; std::vector<char> off = gone; off[top] = 0; unpair(own, off); for (auto &c : b.touch.caps) if (gone[c.body] && c.body != top) c.r = -1;
	mj_setConst(own, b.x); b.reweighed(); for (size_t i = 0; i < A->body.size(); i++) if (gone[A->body[i]]) break_bone(i, 0);
}
// Cut in two at the waist, at this height in rest space: hips, legs and the lowest of the spine weigh and touch nothing any more
void Demon::halve(double y) {
	for (const Lost &l : lost) if (l.limb == 6) return; lost.push_back({6, Vector3(0, y, 0), Vector3(0, -1, 0)}); std::vector<char> gone; std::vector<int> cut_ = halveModel(own, b.x, gone); b.reweighed(); for (auto &c : b.touch.caps) if (gone[c.body]) c.r = -1;
	if (carry.empty()) carry.assign(b.nu, 1.); for (int c : cut_) carry[c] = 0; for (size_t i = 0; i < A->body.size(); i++) if (gone[A->body[i]] == 1) break_bone(i, 0); refresh(); crawler->half = true;
}
void Demon::whole_again() { if (lost.empty()) return; crawler->half = false; lost.clear(); mju_copy(own->body_mass, A->m->body_mass, own->nbody); mju_copy(own->body_inertia, A->m->body_inertia, 3 * own->nbody); std::copy(A->m->geom_contype, A->m->geom_contype + own->ngeom, own->geom_contype); std::copy(A->m->geom_conaffinity, A->m->geom_conaffinity + own->ngeom, own->geom_conaffinity); std::copy(A->m->pair_gap, A->m->pair_gap + own->npair, own->pair_gap); std::copy(A->m->pair_margin, A->m->pair_margin + own->npair, own->pair_margin); auto keep = b.touch.solids; b.touch.init(own); b.touch.solids = keep; mj_setConst(own, b.x); b.reweighed(); }
// A ball round each part, for skipping those out of reach. Kept while the pose stays: nine pellets meet the same one
void Demon::measure(const vector<Transform3D> &X) const {
	if (fleshPose == shown) return; fleshPose = shown; fleshed.assign(A->parts.size(), 0); flesh.resize(A->parts.size()); bits.resize(A->parts.size()); around.resize(A->parts.size());
	for (size_t i = 0; i < A->parts.size(); i++) { const auto &R = A->reach[i]; Vector3 c; for (auto &q : R) c += X[q.bone].xform(q.c) / R.size(); float r = 0; for (auto &q : R) r = std::max(r, (float)X[q.bone].xform(q.c).distance_to(c) + q.r); around[i] = Vector4(c.x, c.y, c.z, r + .003f); }
}
Dictionary Demon::raycast(const Vector3 &o, const Vector3 &dir) const {
	Dictionary r; float best = 1e9; vector<Transform3D> X(shown.size()); for (size_t i = 0; i < X.size(); i++) X[i] = shown[i] * A->bind[i]; int part = -1, bone = -1; Vector3 rest, nor; float sv = 0;
	measure(X);
	for (size_t i = 0; i < A->parts.size(); i++) {
		if (hidden[i] || (!skipPart.empty() && skipPart[i])) continue; { const Vector4 &q = around[i]; if (!passes(o, dir, Vector3(q.x, q.y, q.z), q.w)) continue; }
		const Part &p = A->parts[i]; float m = p.mirror ? -1 : 1; vector<Vector3> &P = flesh[i]; bool done = fleshed[i]; fleshed[i] = 1; P.resize(p.nv + 2); Vector3 lo(1e9, 1e9, 1e9), hi = -lo; if (done) { lo = P[p.nv]; hi = P[p.nv + 1]; }
		else for (int k = 0; k < p.nv; k++) { const float *v = &A->V[18 * (p.v0 + k)]; const uint8_t *s = &A->S[8 * (p.sk + k)]; Vector3 a(v[0] * m, v[1], v[2]), q; for (int j = 0; j < 4; j++) if (s[4 + j]) q += X[s[j]].xform(a) * (s[4 + j] / 255.f); P[k] = q; lo = lo.min(q); hi = hi.max(q); }
		P[p.nv] = lo; P[p.nv + 1] = hi;
		if (!done) { auto B = balls(p.nf, [&](int k, int j) { return P[A->F[3 * (p.f0 + k) + j]]; }); bits[i].resize(B.size()); for (size_t k = 0; k < B.size(); k++) bits[i][k] = Vector4(B[k].c.x, B[k].c.y, B[k].c.z, B[k].r); }
		if (!AABB(lo - Vector3(.002, .002, .002), hi - lo + Vector3(.004, .004, .004)).intersects_ray(o, dir)) continue;
		if (passed) best = 1e9; float out = -1;
		for (int k = 0; k < p.nf; k++) {
			if (k % BIT == 0) { const Vector4 &q = bits[i][k / BIT]; if (!passes(o, dir, Vector3(q.x, q.y, q.z), q.w)) { k += BIT - 1; continue; } }
			const uint32_t *f = &A->F[3 * (p.f0 + k)]; float t, u, v; Vector3 e1 = P[f[1]] - P[f[0]], e2 = P[f[2]] - P[f[0]]; if (!tri(o, dir, P[f[0]], e1, e2, t, u, v) || (t >= best && !passed)) continue;
			const float *a = &A->V[18 * (p.v0 + f[0])], *b_ = &A->V[18 * (p.v0 + f[1])], *c = &A->V[18 * (p.v0 + f[2])]; auto mix = [&](int j) { return a[j] * (1 - u - v) + b_[j] * u + c[j] * v; }; Vector3 q(mix(0) * m, mix(1), mix(2)); float s = mix(16);
			bool gone = cut[i].y >= 0 && fabsf(s - cut[i].x) < cut[i].y + .006f; for (const Vector4 &h : holes[i]) if (q.distance_to(Vector3(h.x, h.y, h.z)) < h.w * .6f) gone = true; if (gone) continue;
			if (!lost.empty()) { const uint8_t *sk = &A->S[8 * (p.sk + f[0])]; int top = 0; for (int j = 1; j < 4; j++) if (sk[4 + j] > sk[4 + top]) top = j; if (off(limbOf[sk[top]], q)) continue; }
			out = std::max(out, t); if (t >= best) continue; best = t; part = i; rest = q; sv = s; nor = e1.cross(e2).normalized();
		}
		if (passed && out >= 0) passed->push_back({(int)i, -1, best, out, sv, rest, nor, rest});
	}
	for (size_t i = 0; i < A->bone.size(); i++) { if ((!skipBone.empty() && skipBone[i]) || !passes(o, dir, X[i].xform(A->boneReach[i].c), A->boneReach[i].r + .002f)) continue; auto g = A->bone[i]; Transform3D inv = X[i].affine_inverse(); Vector3 oo = inv.xform(o), dd = inv.basis.xform(dir), du = dd.normalized(); if (passed) best = 1e9; float out = -1; for (int k = 0; k < g[3]; k++) { if (k % BIT == 0) { const auto &q = A->boneBits[i][k / BIT]; if (!passes(oo, du, q.c, q.r)) { k += BIT - 1; continue; } } const uint32_t *f = &A->bF[3 * (g[2] + k)]; auto P_ = [&](int j) { const float *v = &A->bV[8 * (g[0] + f[j])]; return Vector3(v[0], v[1], v[2]); }; Vector3 a = P_(0), e1 = P_(1) - a, e2 = P_(2) - a; float t, u, v; if (tri(oo, dd, a, e1, e2, t, u, v) && (passed || t < best) && !off(limbOf[i], oo + dd * t, true)) { out = std::max(out, t); if (t >= best) continue; best = t; part = -1; bone = i; rest = oo + dd * t; nor = X[i].basis.xform(e1.cross(e2)).normalized(); } }
		if (passed && out >= 0) passed->push_back({-1, (int)i, best, out, 0, rest, nor, oo + dd * out}); }
	if (passed) return r;
	if (best > 1e8) return r; if (nor.dot(dir) > 0) nor = -nor; r["distance"] = best; r["point"] = o + dir * best; r["normal"] = nor; r["part"] = part; r["rest"] = rest; r["s"] = sv;
	if (part >= 0) { Vector3 pt = o + dir * best; float bd = 1e9; const Part &p = A->parts[part]; for (int j = 0; j < 4; j++) if (p.cw[j] > .05f) { float d = pt.distance_to(shown[p.cb[j]].origin); if (d < bd) { bd = d; bone = p.cb[j]; } } } r["bone"] = bone; return r;
}
// Everything on a bullet's line, nearest first: each muscle and bone with where it goes in, how far it is until it is out again, and what was left of the muscle
Array Demon::through(const Vector3 &o, const Vector3 &dir, const PackedByteArray &parts, const PackedByteArray &bones) const {
	vector<Pass> all; passed = &all; skipPart.assign(parts.ptr(), parts.ptr() + parts.size()); skipBone.assign(bones.ptr(), bones.ptr() + bones.size()); raycast(o, dir); passed = nullptr; skipPart.clear(); skipBone.clear(); std::sort(all.begin(), all.end(), [](const Pass &a, const Pass &b) { return a.in < b.in; }); Array r;
	for (const Pass &q : all) {
		Dictionary h; Vector3 n = q.nor.dot(dir) > 0 ? -q.nor : q.nor, pt = o + dir * q.in; int bone = q.bone; if (q.part >= 0) { float bd = 1e9; const Part &p = A->parts[q.part]; for (int j = 0; j < 4; j++) if (p.cw[j] > .05f) { float d = pt.distance_to(shown[p.cb[j]].origin); if (d < bd) { bd = d; bone = p.cb[j]; } } }
		h["distance"] = q.in; h["thick"] = q.out - q.in; h["point"] = pt; h["exit"] = o + dir * q.out; h["normal"] = n; h["part"] = q.part; h["rest"] = q.rest; h["last"] = q.last; h["s"] = q.s; h["bone"] = bone; h["left"] = q.part >= 0 ? st[q.part].health : 1.; r.push_back(h);
	}
	return r;
}
Dictionary Demon::raycast_but(const Vector3 &o, const Vector3 &dir, const PackedByteArray &parts, const PackedByteArray &bones) const {      // as raycast, but blind to these parts and bones
	skipPart.assign(parts.ptr(), parts.ptr() + parts.size()); skipBone.assign(bones.ptr(), bones.ptr() + bones.size()); Dictionary r = raycast(o, dir); skipPart.clear(); skipBone.clear(); return r;
}
// ---- a second neck: where a point of the body at rest goes when its neck is bent out to one side. c: side, lean, root, nod, size, from, to (two_heads.gd explains them)
struct Carry { float side, lean, root, nod, size, from, to; };
static float ss(float a, float b, float x) { float t = std::min(1.f, std::max(0.f, (x - a) / (b - a))); return t * t * (3 - 2 * t); }
static Vector3 bendPoint(const Vector3 &p, const Carry &c, bool gather) {
	float L = c.to - c.from, u = std::min(1.f, std::max(0.f, (p.y - c.from) / L)), th = c.lean * ss(0, 1, u), x = c.root * ss(0, .75f, u), y = c.from, f = 0, stop = std::min(p.y, c.to) - c.from; const int n = 8;
	if (stop > 0) for (int i = 0; i < n; i++) { float q = (i + .5f) / n * stop / L, a = c.lean * ss(0, 1, q); x += sinf(a) * stop / n; y += cosf(a) * stop / n; f += sinf(c.nod * q) * stop / n; } else y = p.y;
	float over = std::max(p.y - c.to, 0.f) * c.size, k = 1 + (c.size - 1) * u, wide = p.x * c.side * k, deep = p.z * k, tilt = c.nod * u, fz = deep * cosf(tilt) + over * sinf(tilt), fy = over * cosf(tilt) - (deep + .02f) * sinf(tilt);
	Vector3 o(x + wide * cosf(th) + fy * sinf(th), y - wide * sinf(th) + fy * cosf(th), fz + f), r(p.x * c.side, p.y, p.z); r = r.lerp(o, std::max(ss(1.45f, 1.52f, p.y), 1 - ss(.045f, .125f, wide)));
	const float m = .016f; if (gather && p.y > c.from && r.x < m) r.x += (m * expf((r.x - m) / m) - .003f - r.x) * ss(c.from, c.from + .05f, p.y);
	return Vector3(r.x * c.side, r.y, r.z);
}
Vector3 Demon::bend_point(const Vector3 &p, const PackedFloat32Array &q, int how) {
	Carry c{q[0], q[1], q[2], q[3], q[4], q[5], q[6]}; if (how < 2) return bendPoint(p, c, how == 0);
	float h = (1 - ss(-.03f, .03f, p.z)) * (1 - ss(.03f, .125f, fabsf(p.x))); return h <= 0 ? p : p.lerp(bendPoint(p, c, false), h);      // the flesh of the back that stays with the body, opening along the fork
}
Array Demon::bend_mesh(const Array &in, const PackedFloat32Array &q, int how, int from, int to) {
	Array a = in.duplicate(); PackedVector3Array P = a[Mesh::ARRAY_VERTEX], N = a[Mesh::ARRAY_NORMAL]; PackedFloat32Array T = a[Mesh::ARRAY_TANGENT]; Vector3 *pp = P.ptrw(), *nn = N.ptrw(); float *tt = T.ptrw(); const float e = .003f; if (to < 0) to = P.size();
	for (int i = from; i < to; i++) {
		Vector3 p = pp[i], n = nn[i], t(tt[4 * i], tt[4 * i + 1], tt[4 * i + 2]); if (p.y < q[5]) continue; Vector3 b = n.cross(t).normalized(); if (b.length_squared() < .5f) b = n.cross(Vector3(0, 1, 0)).normalized();
		Vector3 g = b.cross(n), o = bend_point(p, q, how), nb = (bend_point(p + b * e, q, how) - o).cross(bend_point(p + g * e, q, how) - o), nt = bend_point(p + t * e, q, how) - o; pp[i] = o;
		if (nb.length_squared() > 1e-16f) { nb.normalize(); nn[i] = nb.dot(n) + .35f < 0 ? -nb : nb; } if (nt.length_squared() > 1e-16f) { nt.normalize(); tt[4 * i] = nt.x; tt[4 * i + 1] = nt.y; tt[4 * i + 2] = nt.z; }
	}
	a[Mesh::ARRAY_VERTEX] = P; a[Mesh::ARRAY_NORMAL] = N; a[Mesh::ARRAY_TANGENT] = T; return a;
}
// keep just the triangles for which side[t] == want
Array Demon::part_of_mesh(const Array &in, const PackedByteArray &side, int want) {
	PackedInt32Array I = in[Mesh::ARRAY_INDEX]; int n = PackedVector3Array(in[Mesh::ARRAY_VERTEX]).size(); vector<int> map(n, -1), keep; PackedInt32Array nx; for (int t = 0; t < side.size(); t++) if (side[t] == want) for (int j = 0; j < 3; j++) { int i = I[3 * t + j]; if (map[i] < 0) { map[i] = keep.size(); keep.push_back(i); } nx.push_back(map[i]); }
	Array o; o.resize(in.size()); int K = keep.size();
	auto pick = [&](auto src) { int w = src.size() / n; decltype(src) d; d.resize(K * w); auto *dp = d.ptrw(); const auto *sp = src.ptr(); for (int j = 0; j < K; j++) for (int q = 0; q < w; q++) dp[j * w + q] = sp[keep[j] * w + q]; return d; };
	for (int k = 0; k < in.size(); k++) { if (k == Mesh::ARRAY_INDEX) continue; switch (in[k].get_type()) { case Variant::PACKED_VECTOR3_ARRAY: o[k] = pick(PackedVector3Array(in[k])); break; case Variant::PACKED_VECTOR2_ARRAY: o[k] = pick(PackedVector2Array(in[k])); break; case Variant::PACKED_COLOR_ARRAY: o[k] = pick(PackedColorArray(in[k])); break; case Variant::PACKED_FLOAT32_ARRAY: o[k] = pick(PackedFloat32Array(in[k])); break; case Variant::PACKED_INT32_ARRAY: o[k] = pick(PackedInt32Array(in[k])); break; default: break; } }
	o[Mesh::ARRAY_INDEX] = nx; return o;
}
// which triangles hang together, for everything above a height: a number per triangle (-1 below), points at the same spot count as one
PackedInt32Array Demon::pieces_of_mesh(const Array &in, double above) {
	PackedInt32Array I = in[Mesh::ARRAY_INDEX], out; PackedVector3Array P = in[Mesh::ARRAY_VERTEX]; int n = P.size(); vector<int> root(n); for (int i = 0; i < n; i++) root[i] = i; auto top = [&](int i) { while (root[i] != i) { root[i] = root[root[i]]; i = root[i]; } return i; };
	std::map<std::array<int, 3>, int> at; for (int i = 0; i < n; i++) if (P[i].y > above) { std::array<int, 3> k{(int)(P[i].x * 20000), (int)(P[i].y * 20000), (int)(P[i].z * 20000)}; auto f = at.find(k); if (f == at.end()) at[k] = i; else root[top(i)] = top(f->second); }
	out.resize(I.size() / 3); int32_t *w = out.ptrw(); for (int t = 0; t < out.size(); t++) if (P[I[3 * t]].y > above) for (int j = 1; j < 3; j++) root[top(I[3 * t + j])] = top(I[3 * t]);
	for (int t = 0; t < out.size(); t++) w[t] = P[I[3 * t]].y > above ? top(I[3 * t]) : -1; return out;
}
Dictionary Demon::raycast_bone(const Vector3 &o, const Vector3 &dir) const {         // the first bone, whatever flesh is in the way
	Dictionary r; float best = 1e9; int bone = -1; Vector3 rest, nor;
	for (size_t i = 0; i < A->bone.size(); i++) { auto g = A->bone[i]; Transform3D X = shown[i] * A->bind[i]; if (!passes(o, dir, X.xform(A->boneReach[i].c), A->boneReach[i].r + .002f)) continue; Transform3D inv = X.affine_inverse(); Vector3 oo = inv.xform(o), dd = inv.basis.xform(dir); for (int k = 0; k < g[3]; k++) { const uint32_t *f = &A->bF[3 * (g[2] + k)]; auto P_ = [&](int j) { const float *v = &A->bV[8 * (g[0] + f[j])]; return Vector3(v[0], v[1], v[2]); }; Vector3 a = P_(0), e1 = P_(1) - a, e2 = P_(2) - a; float t, u, v; if (tri(oo, dd, a, e1, e2, t, u, v) && t < best && !off(limbOf[i], oo + dd * t, true)) { best = t; bone = i; rest = oo + dd * t; nor = X.basis.xform(e1.cross(e2)).normalized(); } } }
	if (bone < 0) return r; if (nor.dot(dir) > 0) nor = -nor; r["distance"] = best; r["point"] = o + dir * best; r["normal"] = nor; r["part"] = -1; r["rest"] = rest; r["s"] = 0.; r["bone"] = bone; return r;
}
void Demon::refresh() { vector<double> h(b.nu, 0), z(b.nu, 0), w(b.nu, 0); for (size_t i = 0; i < st.size(); i++) for (int c : A->parts[i].cables) { double v = A->parts[i].vol + 1e-3; h[c] += v * st[i].health; z[c] += v * st[i].seized; w[c] += v; } for (int c = 0; c < b.nu; c++) if (w[c] > 0) { b.health[c] = h[c] / w[c] * (carry.size() ? carry[c] : 1.); b.seized[c] = z[c] / w[c] > .5 ? 1 : 0; } recheck = true; }
double Demon::wound(int i, const Vector3 &rest, double s, double rad) {              // a hole, and the share of the muscle's cross-section it takes with it; below a quarter left, the rest tears
	State &q = st[i]; const Part &p = A->parts[i]; if (holes[i].size() >= 3) holes[i].erase(holes[i].begin()); holes[i].push_back(Vector4(rest.x, rest.y, rest.z, std::min(rad, std::max(.008, p.r * .8 + .004)))); double R = std::max(.006, p.r); q.health = std::max(0., q.health - rad * rad / (R * R) * .85);
	if (q.health < .25 && cut[i].y < 0) { q.health = 0; q.seized = 0; cut[i] = Vector2(s, std::min(.016, .005 + .35 * p.r)); q.cutAge = 0; } refresh();
	if (inst[i].is_valid()) { RenderingServer *Rs = RenderingServer::get_singleton(); const char *n[3] = {"wound", "wound_2", "wound_3"}; for (size_t k = 0; k < holes[i].size(); k++) Rs->instance_geometry_set_shader_parameter(inst[i], n[k], holes[i][k]); Rs->instance_geometry_set_shader_parameter(inst[i], "seized", q.seized); }
	return q.health;
}
Array Demon::blast(const Vector3 &at, double rad) const {                          // every part with flesh within reach: where it was nearest, and how much of the blast it gets
	Array out; vector<Transform3D> X(shown.size()); for (size_t i = 0; i < X.size(); i++) X[i] = shown[i] * A->bind[i]; measure(X);
	for (size_t i = 0; i < A->parts.size(); i++) {
		if (hidden[i] || cut[i].y >= 0) continue; { const Vector4 &q = around[i]; if (Vector3(q.x, q.y, q.z).distance_to(at) > q.w + rad) continue; } const Part &p = A->parts[i]; float m = p.mirror ? -1 : 1, best = rad * rad; int bk = -1;
		for (int k = 0; k < p.nv; k++) { const float *v = &A->V[18 * (p.v0 + k)]; const uint8_t *s = &A->S[8 * (p.sk + k)]; Vector3 a(v[0] * m, v[1], v[2]), q; for (int j = 0; j < 4; j++) if (s[4 + j]) q += X[s[j]].xform(a) * (s[4 + j] / 255.f); float d = q.distance_squared_to(at); if (d < best) { best = d; bk = k; } }
		if (bk < 0) continue; const float *v = &A->V[18 * (p.v0 + bk)]; Dictionary r; r["part"] = (int)i; r["rest"] = Vector3(v[0] * m, v[1], v[2]); r["s"] = v[16]; r["share"] = 1 - sqrt(best) / rad; out.push_back(r);
	}
	return out;
}
void Demon::seize(int i, bool on) { if (st[i].health <= 0) return; st[i].seized = on; refresh(); if (inst[i].is_valid()) RenderingServer::get_singleton()->instance_geometry_set_shader_parameter(inst[i], "seized", on ? 1. : 0.); }
void Demon::heal(int i) { st[i].health = 1; st[i].seized = 0; holes[i].clear(); cut[i] = Vector2(0, -1); refresh(); }
void Demon::shove(int i, const Vector3 &pt, const Vector3 &f, double secs) { int k = A->body[i]; Vector3 l = shown[i].affine_inverse().xform(pt); Eigen::Vector3d at = down(l); b.pushes.push_back({k, down(f), at, secs}); }
void Demon::reel(const Vector3 &at, const Vector3 &dir, double ns) { b.hit(Eigen::Vector3d(at.x, -at.z, at.y), Eigen::Vector3d(dir.x, -dir.z, dir.y), ns); }
void Demon::stun(int bone, double local, double overall) {                          // a hard hit knocks the strength out of the muscles round it, and a little out of all of them, for a fraction of a second
	for (size_t i = 0; i < A->parts.size(); i++) { const Part &p = A->parts[i]; bool near_ = false; for (int k = 0; k < 4; k++) near_ |= p.cb[k] == bone && p.cw[k] > .15; double v = std::max(near_ ? local : 0., overall); for (int c : p.cables) b.stun[c] = std::min(.97, std::max(b.stun[c], v)); }
}
void Demon::break_bone(int bone, double left) {                                       // the muscles on a broken bone still pull, but on a loose end: only this share gets through to the limb
	if (carry.empty()) carry.assign(b.nu, 1.); std::vector<char> on(b.nu, 0);
	for (const Part &p : A->parts) { bool on_ = false; for (int k = 0; k < 4; k++) on_ |= p.cb[k] == bone && p.cw[k] > .12; if (on_) for (int c : p.cables) on[c] = 1; }
	for (int c = 0; c < b.nu; c++) if (on[c]) carry[c] = std::min(carry[c], left); refresh();
}
void Demon::kick(int i, const Vector3 &v) { st[i].v += v; } void Demon::set_hidden(int i, bool h) { hidden[i] = h; } void Demon::limp(bool on) { crawler->stop(); b.active = !on; }
PackedFloat32Array Demon::health() const { PackedFloat32Array a; a.resize(st.size()); for (size_t i = 0; i < st.size(); i++) a.set(i, st[i].health); return a; }
PackedFloat32Array Demon::seized() const { PackedFloat32Array a; a.resize(st.size()); for (size_t i = 0; i < st.size(); i++) a.set(i, st[i].seized); return a; }
AABB Demon::part_box(int i) const { const Part &p = A->parts[i]; float m = p.mirror ? -1 : 1; Vector3 lo(1e9, 1e9, 1e9), hi = -lo; for (int k = 0; k < p.nv; k++) { const float *v = &A->V[18 * (p.v0 + k)]; Vector3 q(v[0] * m, v[1], v[2]); lo = lo.min(q); hi = hi.max(q); } return AABB(lo, hi - lo); }
PackedFloat32Array Demon::activation() const { PackedFloat32Array a; a.resize(st.size()); for (size_t i = 0; i < st.size(); i++) a.set(i, st[i].act); return a; }
Dictionary Demon::status() const { Dictionary r; r["standing"] = b.active; r["fell_at"] = fell; r["falling"] = b.active && crawler->what == Crawler::OFF && (b.d->subtree_com[2] < .74 || b.d->xpos[3 * b.bHead + 2] < 1.2); r["time"] = ticks * b.dt; r["sway"] = b.comerr.head<2>().norm(); r["effort"] = b.a.size() ? b.a.mean() : 0.; r["floor_newtons"] = b.floorN; r["ms_per_tick"] = ms; r["head_height"] = b.d->xpos[3 * b.bHead + 2]; return r; }
Dictionary Demon::abilities() const {                                              // 0..1 against the unhurt body; the raw numbers beside them
	Dictionary r; const char *z[2] = {"_r", "_l"}; for (int i = 0; i < 2; i++) { r[String("leg") + z[i]] = can.leg[i]; r[String("step") + z[i]] = can.step[i]; r[String("reach") + z[i]] = can.reach[i]; r[String("swing") + z[i]] = can.swing[i]; r[String("grip") + z[i]] = can.grip[i]; r[String("support") + z[i]] = can.support[i]; r[String("lift_n") + z[i]] = can.lift[i]; r[String("grip_n") + z[i]] = can.squeeze[i]; } for (int i = 2; i < can.arms; i++) { const String n = String("_low") + z[i - 2]; r["reach" + n] = can.reach[i]; r["swing" + n] = can.swing[i]; r["grip" + n] = can.grip[i]; }
	r["upright"] = can.upright; return r;
}
// ---- moving about and attacking. Points are in the demon node's own space.
static godot::Vector3 upv(const Eigen::Vector3d &p) { return Vector3(p[0], p[2], -p[1]); }
bool Demon::crawl_to(const Vector3 &at) { if (b.active) return false; crawler->goTo(at.x, -at.z, .5); if (crawler->what == Crawler::OFF) crawler->start(); if (crawler->what == Crawler::SHOOT) { crawler->what = Crawler::CRAWL; crawler->t = 0; for (int k = 0; k < b.n; k++) crawler->from[k] = b.d->qpos[b.ind[k]]; } return true; }  // only once it is on the floor
bool Demon::prone_aim(const Vector3 &at) { proneAt = Eigen::Vector3d(at.x, -at.z, at.y); return arms->weapon == Arms::GUN && arms->armed < 2 && crawler->shoot(arms->armed); }
bool Demon::get_up() { return crawler->getUp(); }
void Demon::lay() { sync(); limp(true); Eigen::VectorXd q; crawler->lie(q); crawler->start(); grab(cur); prev = cur; shown = cur; }      // face down on the floor, at once: for one that is made out of sight
void Demon::stop_crawl() { crawler->stop(); }
bool Demon::lash_at(int side, const Vector3 &at) { if (!crawler->grab(side)) return false; crawler->atSpot = true; crawler->reachFor = Eigen::Vector2d(at.x, -at.z); return true; }
void Demon::cling(bool on) { crawler->hang = on; }
bool Demon::lash(int side) { crawler->atSpot = false; return crawler->grab(side); }
Dictionary Demon::crawl_state() const { Dictionary r; static const char *N[] = {"off", "rolling over", "crawling", "grabbing", "shooting", "getting up", "getting up", "rolling over", "getting up", "getting up", "getting up"}; r["doing"] = N[crawler->what]; r["chest_down"] = crawler->chestDown(); r["grabbed"] = crawler->grabbed; r["nearest"] = crawler->nearest; r["off"] = crawler->headingError(); r["rolls"] = crawler->rolls; r["ups"] = ups; Eigen::Vector2d h = crawler->head(); r["head"] = Vector3(h[0], 0, -h[1]); return r; }
void Demon::walk_to(const Vector3 &at, double v, double within) { b.walkTo(at.x, -at.z, v, within); } void Demon::run_in() { arms->runIn(); }
void Demon::loll(const Vector3 &at, double loose) { lollTo = Eigen::Vector3d(at.x, at.y, at.z); slack = loose; }      // turned, nodding and hanging to one side (radians), on top of where it looks; loose: how little holds it there, 0 to 1
void Demon::throw_over(const Vector3 &deg) { b.thrown = Eigen::Vector3d(deg.x, deg.y, deg.z) * (M_PI / 180); }
void Demon::charge(bool on) { b.charging = on; } void Demon::set_walk(const Dictionary &q) { base = q.has("rush") && gaits.count("rush") ? gaits["rush"] : q.size() > 12 ? Gait() : usual; Array k = q.keys(); for (int i = 0; i < k.size(); i++) { std::string n = String(k[i]).utf8().get_data(); for (int j = 0; j < Gait::N; j++) if (n == gaitInfo[j].name) base.data()[j] = (double)q[k[i]]; } if (limping.empty()) { b.gait = base; } runs_ = q.has("run") && canRun; b.setRun(runs); recheck = true; }  // its way of walking while the legs are good; names as in the trainer's files
void Demon::turn_to(const Vector3 &at) { b.turnTo(at.x, -at.z); } double Demon::off_heading(const Vector3 &at) const { Eigen::Vector2d w = b.where(); double e = atan2(at.x - w[0], -(-at.z - w[1])) - b.heading; while (e > M_PI) e -= 2 * M_PI; while (e < -M_PI) e += 2 * M_PI; return e; }  // + is to its left
void Demon::halt() { b.stop(); }
Vector3 Demon::position() const { auto w = b.where(); return Vector3(w[0], 0, -w[1]); }
double Demon::facing() const { return b.heading; }                                      // radians about the up axis; 0 = towards +Z
Dictionary Demon::walking() const { Dictionary r; r["going"] = b.going; r["phase"] = b.phase(); r["running"] = b.run; r["gathering"] = b.gathering; r["limp"] = String(limping.c_str()); r["lame"] = lame; r["steps"] = b.steps; r["foot"] = b.sw; auto f = b.footCentre(0), g = b.footCentre(1); r["right_foot"] = Vector3(f[0], 0, -f[1]); r["left_foot"] = Vector3(g[0], 0, -g[1]); return r; }
bool Demon::load_gait(const String &file) { return loadGait(ProjectSettings::get_singleton()->globalize_path(file).utf8().get_data(), b.gait); }
void Demon::strike(const Dictionary &d, int side, const Vector3 &at, double pace) {
	if (!b.active) return; lead(side); Move m; Array k = d["keys"]; for (int i = 0; i < k.size(); i++) { Array e = k[i], a = e[1]; Move::Key q; q.t = e[0]; for (int j = 0; j < 7; j++) q.arm[j] = a[j]; q.twist = e[2]; q.lean = e[3]; m.keys.push_back(q); } m.strike = d.get("strike", 1); m.seek = d.get("seek", true); m.hold = d.get("hold", 0.); m.far = d.get("far", 0.); m.up = d.get("up", 0.); m.strong = d.get("strong", 1.); m.fast = d.get("fast", 0.); arms->strike(m, side < arms->many ? side : side & 1, down(at), pace);
}
void Demon::aim_at(const Vector3 &at, bool both) { if (b.active && arms->weapon == Arms::GUN) arms->aimAt(down(at), both); } void Demon::rest_arms() { arms->rest(); } void Demon::fetch() { if (b.active && arms->weapon != Arms::BARE) arms->fetch(); }
void Demon::gun_shape(double kg, double fore, const Vector3 &mouth) { arms->gunKg = kg; arms->fore = fore; arms->tilt = fore > 0 ? -30 / 57.29578 : 0; arms->gunMouth = Eigen::Vector3d(mouth.x, -mouth.z, mouth.y); }
void Demon::hold_weapon(int kind, int side) { lead(side); arms->take((Arms::Weapon)kind, side); recheck = true; } void Demon::drop_weapon() { arms->drop(); recheck = true; }
void Demon::lead(int side) { if (hands.size() > 1 && side >= 0 && side < (int)hands.size()) arms = hands[side]; }
double Demon::fire(double ns) { arms->recoil(ns); return arms->aimError; }
Dictionary Demon::arm_state() const { Dictionary r; r["busy"] = arms->busy(); r["behind"] = arms->behind; r["fetching"] = arms->act == Arms::FETCH; r["apart"] = arms->weapon == Arms::BARE ? 9. : arms->apart(); r["aiming"] = arms->act == Arms::AIM; r["hit"] = arms->hit; r["hit_speed"] = arms->hitSpeed; r["hit_at"] = upv(arms->hitAt); r["nearest"] = arms->nearest; r["near_t"] = arms->nearT; r["target"] = upv(arms->target); r["shoulder"] = upv(Eigen::Map<Eigen::Vector3d>(b.d->xpos + 3 * arms->bShoulder[arms->side])); r["top_speed"] = arms->topSpeed; r["aim_error"] = arms->aimError; r["out_of_reach"] = arms->short_; r["side"] = arms->side; r["weapon"] = (int)arms->weapon; r["weapon_side"] = arms->armed; r["muzzle"] = upv(arms->muzzle()); r["aim"] = upv(arms->aim()); r["time"] = arms->t; r["length"] = arms->length(); return r; }
Transform3D Demon::hand_pose(int s) const { if (s < 0 || s >= arms->many) return Transform3D(); auto g = arms->grip(s); return Transform3D(upR(b.d->xmat + 9 * arms->bHand[s]), upv(g)); }
void Demon::_bind_methods() {
#define M(n, ...) ClassDB::bind_method(D_METHOD(#n, ##__VA_ARGS__), &Demon::n)
	M(raycast_but, "from", "dir", "parts", "bones"); ClassDB::bind_static_method("Demon", D_METHOD("bend_point", "point", "carry", "how"), &Demon::bend_point); ClassDB::bind_static_method("Demon", D_METHOD("bend_mesh", "mesh", "carry", "how", "from", "to"), &Demon::bend_mesh);
	ClassDB::bind_static_method("Demon", D_METHOD("part_of_mesh", "mesh", "side", "want"), &Demon::part_of_mesh); ClassDB::bind_static_method("Demon", D_METHOD("pieces_of_mesh", "mesh", "above"), &Demon::pieces_of_mesh);
	M(setup, "dir"); M(parts); M(bones); M(part_mesh, "part"); M(merged_mesh, "parts"); M(merged_bones); M(state_bytes, "glow"); M(set_instance, "part", "rid"); M(bind, "bone"); M(bone_pose, "bone"); M(bone_middle, "bone"); M(halve, "height"); M(lumps); M(press, "lump", "force", "secs"); M(gun_shape, "kg", "fore", "mouth"); M(lead, "side"); M(reset); M(reset_soon); M(set_pose, "degrees", "lower"); M(through, "origin", "direction", "without_parts", "without_bones"); M(advance, "ticks"); M(charge, "on"); M(run_in); M(throw_over, "degrees"); M(loll, "at", "loose"); M(sync); M(show_on, "skeleton", "alpha"); M(push_state, "wobble", "glow"); M(raycast, "origin", "direction"); M(raycast_bone, "origin", "direction"); M(wound, "part", "rest", "s", "radius"); M(seize, "part", "on"); M(break_bone, "bone", "left"); M(level, "bone", "rest"); M(sever, "bone", "rest", "dir"); M(set_solids, "solids"); M(knows, "gait"); M(look_at_point, "at", "eager"); M(touching); M(blast, "at", "radius"); M(heal, "part"); M(shove, "bone", "point", "force", "seconds"); M(kick, "part", "velocity"); M(set_hidden, "part", "hidden"); M(health); M(seized); M(part_box, "part"); M(activation); M(status); M(abilities); M(limp, "on"); M(crawl_to, "at"); M(stop_crawl); M(get_up); M(lay); M(prone_aim, "at"); M(lash, "side"); M(cling, "on"); M(lash_at, "side", "at"); M(crawl_state); M(walk_to, "at", "speed", "stop_within"); M(halt); M(turn_to, "at"); M(set_walk, "settings"); M(reel, "at", "dir", "ns"); M(stun, "bone", "local", "overall"); M(off_heading, "at"); M(position); M(facing); M(walking); M(load_gait, "file"); M(default_gait); M(strike, "move", "side", "at", "pace"); M(aim_at, "at", "both_hands"); M(rest_arms); M(fetch); M(hold_weapon, "kind", "side"); M(drop_weapon); M(fire, "recoil_ns"); M(arm_state); M(hand_pose, "side"); M(is_limp);
}
