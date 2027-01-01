// Godot face of the muscle body: loads the anatomy, runs the physics on its own thread, answers shots.
#pragma once
#include "abilities.h"
#include "arms.h"
#include "crawl.h"
#include <map>
#include <string>
#include "muscle_body.h"
#include <condition_variable>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/skeleton3d.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <mutex>
#include <thread>
struct Part { int v0, nv, f0, nf, sk, layer, orig; bool mirror, soft; double vol, r; std::vector<int> cables; float c[3]; float cw[4]; int cb[4]; std::vector<std::pair<int, float>> by; };   // by: who it touches, and how much
struct Anatomy {                                                        // shared by every demon, read only
	mjModel *m = nullptr; std::vector<Part> parts; std::vector<float> V, bV; std::vector<uint32_t> F, bF; std::vector<uint8_t> S; std::vector<int8_t> out;
	std::vector<int> body; std::vector<godot::Transform3D> bind; std::vector<std::array<int, 4>> bone; godot::Array info, bones; std::vector<double> stand;
	struct Ball { int bone; godot::Vector3 c; float r; }; std::vector<std::vector<Ball>> reach; std::vector<Ball> boneReach; std::vector<std::vector<Ball>> boneBits;   // round each part, for every bone that moves it, and round each bone: what a bullet cannot be near, it need not be tested against
};
class Demon : public godot::RefCounted {
	GDCLASS(Demon, godot::RefCounted)
	const Anatomy *A = nullptr; mjModel *own = nullptr; MuscleBody b; Arms *arms = nullptr; std::vector<Arms *> hands;      // arms: the one that the commands go to. With four arms each hand has its own, so that all four can be busy
	struct Crew : MuscleBody::Extra { std::vector<Arms *> &all; Crew(std::vector<Arms *> &a) : all(a) {} bool was = false; void tasks(MuscleBody &b) override { bool busy = false; for (Arms *a : all) { busy |= a->busy(); a->tasks(b); } if (was && !busy) { b.tipped = 0; b.tremor = 0; b.guard = 1; } was = busy; } } *crew = nullptr; void lead(int side);
	 Crawler *crawler = nullptr; Eigen::Vector3d proneAt{0, 0, 0}; bool ok = false; Eigen::VectorXd target, home; double drop = 0; int ticks = 0; double ms = 0;
	std::vector<godot::Transform3D> prev, cur, shown;                    // per drawn bone, in Godot axes
	struct State { double health = 1, seized = 0, act = 0, shownAct = -1; float bulge = 0; double cutAge = 9; godot::Vector3 x, v, at, vel; bool first = true; godot::Vector4 sent, drive; };
	struct Lost { int limb; godot::Vector3 at, dir; }; std::vector<Lost> lost; std::vector<int> limbOf; bool off(int limb, const godot::Vector3 &rest, bool bone = false) const; void halve(double y); void whole_again(); std::vector<double> carry; int bNeck = -1, bSkull = -1; std::vector<int> neckParts; double necks = 1, eager = 0; Eigen::Vector3d lookAt{0, -3, 1.6}, ang{0, 0, 0}, angV{0, 0, 0}; void turnHead(std::vector<godot::Transform3D> &t); void aimHead(); // the head's own turn against the chest: yaw, pitch, roll
	 std::vector<State> st; std::vector<double> len0; std::vector<godot::RID> inst; std::vector<char> hidden; std::vector<std::vector<godot::Vector4>> holes; std::vector<godot::Vector2> cut;
	std::thread th; std::mutex mu; std::condition_variable cv; int want = 0; bool busy = false, quit = false; double fell = -1; bool autofall = true; Abilities can{}; bool recheck = true; int checking = -1; Abilities partly{}; mutable std::vector<std::vector<godot::Vector3>> flesh; mutable std::vector<char> fleshed; mutable std::vector<std::vector<godot::Vector4>> bits; mutable std::vector<godot::Vector4> around; mutable std::vector<godot::Transform3D> fleshPose; void measure(const std::vector<godot::Transform3D> &X) const; bool fresh = false, wantReset = false; void resetNow();
	void loop(); void tickOnce(); void limp_gait(); Gait base, usual; void learn_crawl4(const std::string &file); void learn_half(const std::string &file); void learn_crawl(const std::string &file, bool one = false); void learn_gaits(const std::string &dir); std::map<std::string, double> rate; std::map<std::string, Gait> gaits; RunGait runs; bool canRun = false, runs_ = false; std::string limping; bool lame = false; void grab(std::vector<godot::Transform3D> &t); void refresh(); void together();
protected:
	static void _bind_methods();
public:
	~Demon();
	bool setup(const godot::String &dir);
	godot::Array parts() const; godot::Array bones() const; godot::Array part_mesh(int i) const; godot::Array merged_mesh(const godot::PackedInt32Array &ids) const; godot::Array merged_bones() const; godot::PackedByteArray state_bytes(bool glow) const; void set_instance(int part, const godot::RID &rid); godot::Transform3D bind(int i) const;
	void reset(); void reset_soon(); void set_pose(const godot::Dictionary &degrees, double lower); void advance(int n); void sync();
	void show_on(godot::Skeleton3D *sk, double alpha); void push_state(double wobble, bool glow);
	godot::Dictionary raycast(const godot::Vector3 &o, const godot::Vector3 &dir) const; double wound(int part, const godot::Vector3 &rest, double s, double radius); godot::Array blast(const godot::Vector3 &at, double radius) const; void seize(int part, bool on); void heal(int part);
	void shove(int bone, const godot::Vector3 &point, const godot::Vector3 &force, double secs); void kick(int part, const godot::Vector3 &v); void set_hidden(int part, bool h);
	godot::PackedFloat32Array health() const; godot::PackedFloat32Array seized() const; godot::AABB part_box(int i) const; godot::PackedFloat32Array activation() const; godot::Dictionary status() const; godot::Dictionary abilities() const; godot::Transform3D bone_pose(int i) const; godot::Vector3 bone_middle(int i) const; godot::PackedVector3Array lumps() const; void press(int lump, const godot::Vector3 &force, double secs); void walk_to(const godot::Vector3 &at, double speed, double stop_within); void halt(); void charge(bool on); void run_in(); void throw_over(const godot::Vector3 &deg); void loll(const godot::Vector3 &at, double loose); Eigen::Vector3d lollTo{0, 0, 0}; double slack = 0; void reel(const godot::Vector3 &at, const godot::Vector3 &dir, double ns); void stun(int bone, double local, double overall); void set_walk(const godot::Dictionary &settings); void turn_to(const godot::Vector3 &at); double off_heading(const godot::Vector3 &at) const; godot::Vector3 position() const; double facing() const; godot::Dictionary walking() const; bool load_gait(const godot::String &file); void default_gait() { b.gait = Gait(); }
	bool crawl_to(const godot::Vector3 &at); void stop_crawl(); bool get_up(); void lay(); int ups = 0; bool prone_aim(const godot::Vector3 &at); bool lash(int side); void cling(bool on); bool lash_at(int side, const godot::Vector3 &at); godot::Dictionary crawl_state() const;
	godot::Dictionary raycast_but(const godot::Vector3 &o, const godot::Vector3 &dir, const godot::PackedByteArray &parts, const godot::PackedByteArray &bones) const; mutable std::vector<char> skipPart, skipBone; godot::Array through(const godot::Vector3 &o, const godot::Vector3 &dir, const godot::PackedByteArray &parts, const godot::PackedByteArray &bones) const; struct Pass { int part, bone; float in, out, s; godot::Vector3 rest, nor, last; }; mutable std::vector<Pass> *passed = nullptr;
	static godot::Vector3 bend_point(const godot::Vector3 &p, const godot::PackedFloat32Array &carry, int how); static godot::Array bend_mesh(const godot::Array &mesh, const godot::PackedFloat32Array &carry, int how, int from, int to);
	static godot::Array part_of_mesh(const godot::Array &mesh, const godot::PackedByteArray &side, int want); static godot::PackedInt32Array pieces_of_mesh(const godot::Array &mesh, double above);
	godot::Dictionary raycast_bone(const godot::Vector3 &o, const godot::Vector3 &dir) const; godot::Dictionary level(int bone, const godot::Vector3 &rest) const; void sever(int bone, const godot::Vector3 &rest, const godot::Vector3 &dir); bool knows(const godot::String &gait) const; void set_solids(const godot::Array &a); void look_at_point(const godot::Vector3 &at, double eager); godot::Dictionary touching() const; void break_bone(int bone, double left); void strike(const godot::Dictionary &move, int side, const godot::Vector3 &at, double pace); void aim_at(const godot::Vector3 &at, bool both_hands); void rest_arms(); void fetch(); void hold_weapon(int kind, int side); void gun_shape(double kg, double fore, const godot::Vector3 &mouth); void drop_weapon(); double fire(double recoil_ns); godot::Dictionary arm_state() const; godot::Transform3D hand_pose(int side) const;
	void limp(bool on); bool is_limp() const { return !b.active || (crawler && crawler->what != Crawler::OFF); }
};
