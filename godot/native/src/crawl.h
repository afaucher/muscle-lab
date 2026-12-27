// Dragging itself along the floor, face down, on its arms, with whatever the legs can add. No balance to keep here: the muscles just follow
// a repeating set of poses, and the floor does the rest. Hands and forearms grip, the wet body slides.
#pragma once
#include "muscle_body.h"
struct CrawlGait {                                                         // all doubles; tuned offline. Degrees, right arm; the left does the same half a beat later
	double beat = 1.492;                                                     // seconds for one reach and pull
	double arm[4][4] = {{43.96, 179.5, -2.075, 44.8}, {64.69, 105.3, -1.809, 47.41}, {81.71, 56.73, 4.826, 89.56}, {49.69, 117.5, 15.37, 107.8}}; // reach, plant, end of the pull, coming back: plane, raise, turn, elbow
	double palm = 14.88, arch = -8.684, sway = -53.22, swayAt = -0.0471, twist = 10.92, twistAt = 0.3099; // palm turn; back bent up; side bend and twist, and when in the beat
	double hip = 0.8786, hipSwing = 13.18, knee = 0.1804, kneeSwing = 50.94, legAt = 0.3342, spread = 10.13;    // legs, if they still work
	double kArm = 1.183, kBack = 1.737, kLeg = 1.175, damp = 0.4027;                        // how firmly each part keeps to its pose
	double turnBend = 12, turnTwist = 0, hold[4] = {40, 90, 0, 90}, wide = 0, turnFull = 45; // to turn: bend that way, the inside arm waits in this pose, the outside arm reaches wider; full turn at this many degrees off
	static const int N = 41; double *data() { return &beat; } const double *data() const { return &beat; }
};
struct RollKey { double t, near_[4], far_[4], trunk[3], legNear[3], legFar[3]; };   // near: the side it rolls onto. Arms as above; trunk: bend, side bend, twist; legs: hip, spread, knee
struct RollGait { double t0 = .45, a[2][17] = {{0, 60, 0, 40, 40, 90, 0, 20, 10, 0, 0, 0, -5, 10, 30, -5, 60}, {20, 150, 0, 40, 130, 85, 0, 20, 10, 10, 35, 0, 0, 10, 60, 20, 60}}, t1 = 1.2, k = 1.5; static const int N = 37; double *data() { return &t0; } };
struct Crawler {
	enum Phase { OFF, ROLL, CRAWL, REST }; Phase what = OFF; RollGait r; int rollSide = 0, rolls = 0; double chestDown() const; Eigen::Vector2d head() const; double headingError() const; bool steer = true;
	using Vec = Eigen::VectorXd; MuscleBody &b; CrawlGait g; double phase = 0, t = 0; Eigen::Vector2d goal{0, 0}; double within = .8; Vec from;
	Crawler(MuscleBody &body); void start(); void stop() { what = OFF; } void goTo(double x, double y, double stopWithin); void tick(); double facing() const; bool faceDown() const; // facing: where the head points, 0 = -y, like heading
	void lie(Vec &q);                                                      // put it on the floor face down, for tests
	void follow(const Vec &qt, double effort = 1);                         // muscles pull the joints towards a pose, with no idea of balance
private:
	int A[2][7], L[2][5], S[3]; Vec kp; void set(Vec &q, int j, double deg); void pickSide();
};
