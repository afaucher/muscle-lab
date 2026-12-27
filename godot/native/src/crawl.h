// Dragging itself along the floor, face down, on its arms, with whatever the legs can add. No balance to keep here: the muscles just follow
// a repeating set of poses, and the floor does the rest. Hands and forearms grip, the wet body slides.
#pragma once
#include "muscle_body.h"
struct CrawlGait {                                                         // all doubles; tuned offline. Degrees, right arm; the left does the same half a beat later
	double beat = 1.5;                                                       // seconds for one reach and pull
	double arm[4][4] = {{60, 150, 0, 35}, {75, 135, 10, 60}, {60, 60, 30, 115}, {35, 95, 0, 100}}; // reach, plant, end of the pull, coming back: plane, raise, turn, elbow
	double palm = 60, arch = -12, sway = 8, swayAt = 0, twist = 8, twistAt = .25; // palm turn; back bent up; side bend and twist, and when in the beat
	double hip = 5, hipSwing = 20, knee = 25, kneeSwing = 25, legAt = .5, spread = 12;    // legs, if they still work
	double kArm = 1, kBack = 1, kLeg = 1, damp = 1;
	static const int N = 33; double *data() { return &beat; } const double *data() const { return &beat; }
};
struct Crawler {
	using Vec = Eigen::VectorXd; MuscleBody &b; CrawlGait g; double phase = 0, t = 0, turn = 0; bool on = false; Eigen::Vector2d goal{0, 0}; double within = .8; Vec from;
	Crawler(MuscleBody &body); void start(); void tick(); double facing() const; bool faceDown() const; // facing: where the head points, 0 = -y, like heading
	void lie(Vec &q);                                                      // put it on the floor face down, for tests
	void follow(const Vec &qt, double effort = 1);                         // muscles pull the joints towards a pose, with no idea of balance
private:
	int A[2][7], L[2][5], S[3]; Vec kp; void set(Vec &q, int j, double deg);
};
