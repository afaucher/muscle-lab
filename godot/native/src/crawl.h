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
	double turnBend = 18.42, turnTwist = -6.789, hold[4] = {119.6, 61.37, 103.9, 46.31}, wide = -71.46, turnFull = 25; // to turn: bend that way, the inside arm waits in this pose, the outside arm reaches wider; full turn at this many degrees off
	static const int N = 41; double *data() { return &beat; } const double *data() const { return &beat; }
};
struct RollGait {                                                          // getting from its back to its front: two poses, tuned offline. In each: near arm (4), far arm (4), trunk bend, side bend, twist, near leg hip, spread, knee, far leg the same. Near is the side it rolls onto
	double t0 = 0.3306, a[2][17] = {{77.58, 83.15, 10.92, 52.45, 8.951, 87.53, -18.53, -0.1388, 54.28, 14.09, 0.5468, -25.79, -57.77, -40.9, 12.21, 72.74, 36.56}, {-10.24, 77.74, 22.75, 49.24, 168.9, 155.9, -59.07, 9.071, 47.82, -43.55, 23.87, -58.8, 56.61, -12.13, 127, 28.13, 83.25}}, t1 = 0.7913, k = 2.298; static const int N = 37; double *data() { return &t0; }
};
struct UpGait {                                                            // from its front to its feet: push up, draw the knees in, feet under, then stand. Both sides alike. Tuned offline
	double t[4] = {0.4432, 0.4019, 0.5848, 0.9832};                                         // seconds to each pose
	double a[4][10] = {{20.32, 49.43, 5.677, 169.5, 73.81, -11.68, -54.44, 19.77, -15.86, 28.94}, {161.3, 83.79, 34.45, 11.39, 90.24, 8.354, 56.48, 126.3, 46.23, 5.578}, {97.92, 128.7, -14.21, 20.77, 14.01, -33.89, 107.3, 143.8, 34.77, 41.73}, {59.44, 166.9, -29.3, -4.369, 67.4, -31.54, 161.5, -39.64, 17.55, 15.23}}; // arm: plane, raise, turn, elbow, palm; back bend; hip, knee, ankle, spread
	double k = 3.962, rise = 2.175, lean = 0.09777, kLeg = 1.995;                        // firmness; seconds to stand up; extra forward lean while rising (rad); firmness of the legs
	static const int N = 48; double *data() { return t; }
};
struct Crawler {
	enum Phase { OFF, ROLL, CRAWL, GRAB, SHOOT, UP, RISE, SWEEP }; Phase then = CRAWL; bool armsBack() const; void sweep(Phase next);   // SWEEP: an arm lying along its side is brought forward round the outside, since straight forward is through the floor
	 UpGait up; double knee0 = 0; bool stood = false; bool getUp();  // UP, RISE: getting to its feet; stood: it made it, and the ordinary balance can take over
	 Eigen::VectorXd gunArm; int gunSide = 0;   // SHOOT: prop itself up and point the gun; gunArm is set from outside every tick
	bool shoot(int side); Phase what = OFF; RollGait r; int rollSide = 0, rolls = 0; double chestDown() const; Eigen::Vector2d head() const; double headingError() const; bool steer = true;
	using Vec = Eigen::VectorXd; MuscleBody &b; CrawlGait g; double phase = 0, t = 0, flipped = 0; Eigen::Vector2d goal{0, 0}; double within = .8; Vec from;
	Crawler(MuscleBody &body); void start(); void stop() { what = OFF; } bool grab(int side); double nearest = 9; Eigen::Vector2d reachFor{0, 0}; bool atSpot = false; int arm = 0; bool grabbed = false;                 // lash out along the floor at the goal; nearest: how close the hand came (m)
	void goTo(double x, double y, double stopWithin); void tick(); double facing() const; bool faceDown() const; // facing: where the head points, 0 = -y, like heading
	void lie(Vec &q);                                                      // put it on the floor face down, for tests
	void follow(const Vec &qt, double effort = 1);                         // muscles pull the joints towards a pose, with no idea of balance
private:
	int A[2][7], L[2][5], S[3]; Vec kp; void set(Vec &q, int j, double deg); void pickSide();
};
