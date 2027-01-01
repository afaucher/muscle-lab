// Arm attacks. An attack is a short list of arm poses with times, kept as data so the game can add its own. At the pose
// marked as the strike, the arm is bent so the fist, claw or weapon goes through the target. The muscles then try to follow.
// Nothing here knows about damage: a weak arm is slower, shorter and shakier because its muscles are.
#pragma once
#include "muscle_body.h"
struct Move {                                                              // right-hand numbers, in degrees; the left hand mirrors them
	struct Key { double t, arm[7], twist, lean; };                         // arm: plane of raising, how far raised, upper-arm turn, elbow, palm turn, wrist sideways, wrist bend
	std::vector<Key> keys; int strike = 1; bool seek = true; double hold = 0, far = 0, up = 0, strong = 1, fast = 0;  // far, up: aim this much past the target, because a heavy arm falls short (m); strike: the key that should land; seek: bend that key to reach the target
};
struct Arms : MuscleBody::Extra {
	using V3 = Eigen::Vector3d; using M3 = Eigen::Matrix3d; using Vec = Eigen::VectorXd;
	enum Act { REST, STRIKE, AIM, FETCH }; enum Weapon { BARE, CLUB, GUN };
	MuscleBody &b; mjModel *own; mjData *k;                               // this body's private model, so a weapon can weigh its hand down; k: scratch, for working out poses
	Act act = REST; int side = 0, armed = 0; Weapon weapon = BARE; double t = 0, pace = 1; bool brace = false; V3 target{0, 0, 0};   // side 0 = right, 1 = left, 2 and 3 the lower pair; armed = the hand with the weapon; brace = other hand steadies the gun
	double nearT = 0, topSpeed = 0, nearest = 9, hitSpeed = 0, aimError = 90, behind = 0, short_ = 0; bool hit = false; double touch = -1; double hitRadius = .22, gunKg = 1.15, fore = 0; V3 gunMouth{.05, -.17, 0}; double tilt = 0; M3 barrel() const;   // fore: how far ahead the other hand holds a long gun, 0 for a pistol
	double hitRadius_ = 0; V3 hitAt{0, 0, 0};   // short_: how far out of reach the target was (m)
	Arms(MuscleBody &body, mjModel *model); ~Arms();
	void strike(const Move &mv, int side, const V3 &at, double pace = 1); void aimAt(const V3 &at, bool bothHands); void fetch(); double apart() const; void rest(); bool busy() const { return act != REST; } double length() const;
	// fetch: the empty hand goes over to the weapon, wherever the other arm has let it hang; apart: how far it still is from it (m)
	Vec handTo(int s, const V3 &at);                                      // for a body on the floor: the arm's pose that puts this hand there
	Vec point(const V3 &at);                                              // for a body on the floor: the armed arm's pose that points the gun at something; call every tick
	void runIn();                                                          // call right after strike(): the body is still coming, so the blow is aimed from where it will be, and corrected while the arm is drawn back
	void take(Weapon w, int side); void drop();                           // weight goes on or off the hand
	void tasks(MuscleBody &b) override; void after();                      // after(): call once per tick, to see what the blow did
	V3 grip(int side, const mjData *d) const; V3 tip(int side, const mjData *d) const; V3 along(int side, const mjData *d) const; V3 grip(int s) const { return grip(s, b.d); } V3 tip(int s) const { return tip(s, b.d); } V3 along(int s) const { return along(s, b.d); }
	V3 muzzle() const, aim() const; M3 hand(int side, const mjData *d) const; void recoil(double newtonSeconds); static Move swipe(), overhead(), backhand(), jab(), clubSwing();
	bool alone = true; int many = 2, bHand[4], bShoulder[4]; std::vector<int> armJ[4];      // how many arms it has: the third and fourth are a lower pair, right and left
	 int jTwist = -1, jLean = -1; double twist = 0, lean = 0;  // add twist and lean to the target pose
private:
	void seek(const V3 &lead, double most); bool coming = false; double raw[7] = {0}; V3 shWas{0, 0, 0}, shV{0, 0, 0}; int seekIn = 0;
	Move mv; Vec gvk, calm; Vec from[4], goalQ[4], q0; V3 lastTip{0, 0, 0}, nudge{0, 0, 0}; bool haveTip = false; double m0[4], ip0[4][3], iq0[4][4], in0[4][3];
	void track(int s, const Vec &q, const Vec &v, const Vec &a, double kp, double w); double reach(int s, Vec &q, const V3 &at, int what, const V3 *dir, int rounds, double tw, double ln); void pose(const Vec &body, int s, const Vec &arm, double tw, double ln);
};
