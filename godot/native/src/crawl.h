// Dragging itself along the floor, face down, on its arms, with whatever the legs can add. No balance to keep here: the muscles just follow
// a repeating set of poses, and the floor does the rest. Hands and forearms grip, the wet body slides.
#pragma once
#include "learned.h"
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
	double t[4] = {0.5799, 0.3418, 0.6534, 1.051};                                         // seconds to each pose
	double a[4][10] = {{21.8, 51.39, 16.06, 176, 68.53, -14.67, -42.65, 30.2, -15.11, 20.48}, {145, 88.56, 44.11, 6.024, 95.99, 6.697, 53.2, 138.6, 36.69, 4.939}, {96.29, 125.7, 4.495, 32.92, 24.31, -33.76, 111.8, 148.6, 31.97, 40.23}, {49.76, 147.1, -30.59, -16.24, 61.43, -35.75, 147.3, -44.36, 11.34, 0}}; // arm: plane, raise, turn, elbow, palm; back bend; hip, knee, ankle, spread
	double k = 4.399, rise = 2.367, lean = 0.1466, kLeg = 2.03;                        // firmness; seconds to stand up; extra forward lean while rising (rad); firmness of the legs
	double sideAbd[2] = {0, 0}, sideBend[2] = {0, 0}, fwdHip[2] = {0, 0}, fwdAnkle[2] = {0, 0}, noStep = 0, riseAt = 0, riseWait = .02, slow = 1.6, firm = 1.5;   // corrections on the way up, in degrees per metre and per metre a second that its weight is off to the side of its feet, or ahead of them; no steps in this share of the rise; go once its weight, and where it is heading, is this far ahead of mid-foot (m); wait while it is further back than this; time and firmness for sweeping an arm round to the front
	static const int N = 61; double *data() { return t; }
};
struct LowGait {                                                           // a second pair of arms while it gets up: where they are in each of UpGait's four poses (plane, raise, turn, elbow, palm)
	double a[4][5] = {{0, 60, 0, 90, 80}, {60, 80, 0, 30, 80}, {90, 85, 0, 10, 80}, {90, 80, 0, 10, 80}}; static const int N = 20; double *data() { return a[0]; }
};
struct LowCrawl {                                                          // a second pair of arms while crawling: how much later in the beat than the arm above it, and how far from that arm's pose in each of its four (plane, raise, turn, elbow)
	double lag = 0, by[4][4] = {{0}}; static const int N = 17; double *data() { return &lag; }
};
struct KneelGait {                                                          // up by way of one knee, after a movement drawn by hand (native/tune/draw.cpp): all fours, back onto the knees, up tall, one foot forward, over it and up
	double pace = .8, first = 0, joints = 1.2, stiff = 90, trunk = 15, up = 6, across = 300, stick = 300, near_ = .09, slow = .25, patience = 1.6, blend = .7, err = 1, last = 999, short_ = 0, apart = .15, clear = .06, learn = 8, stops = 30, inside = .06, fall = .1, swift = 1, push = 30, pull = 40, handIn = .16, handStep = .2, handTime = .3, handRest = .1; // speed against the recording; row to start from; how much each aim counts; how close its weight must come (m), how still (m/s) and how long it waits for that (s)
	static const int N = 28; double *data() { return &pace; }
};
struct Crawler {
	bool half = false, knowsHalf = false; RollGait halfRoll; CrawlGait halfCrawl; double halfApart = .5;   // cut off at the waist: its own way of rolling over and dragging along. halfApart: how far behind the right arm the left one is, .5 = in turn, 0 = both together
	LowCrawl lowCrawl; bool lowOwn = false; LowGait low; bool useLow = false; double bearSteps = 8, bearClose = .24, bearStep = .3, bearRest = .12, handsIn = .1, handStride = .22, handSwing = .28, handPause = .08, handStepAt = 0; int stepHand = -1; bool handTurn = false; double handLead = .2; Eigen::Vector3d handFrom, handGo; double lowBy[3] = {0, 12, 20};  bool lowArms();                       // lowArms: this body has a second pair and is to push with them too; false if it has none
	KneelGait kneel; bool useKneel = false; std::vector<std::vector<double>> way; std::vector<std::vector<double>> kneeWay, foldWay; bool folded = false, useFold = false; double foldFrom = .5, foldNear = .2; bool onFeet(double near_) const; bool learnWay(const char *file, bool fold = false); double row = 0, held = 0, spent = 0; Eigen::Vector3d swungFrom; int swungAt = -1; Eigen::Vector2d stepOut; double aside = 0, far_ = 1; int tips = 0; bool vary = true; double sweepSlow = 1, sweepFirm = 1.5, sweepTurn = 0, sweepWide = 14; int handUp = -1; double handAt = 0; Eigen::Vector3d handTo; int stage = 0, foot_ = 1; void startKneel(bool fold = false); void tickKneel(); std::vector<int> partOf;   // foot_: the foot that comes through, 1 left
	enum Phase { OFF, ROLL, CRAWL, GRAB, SHOOT, UP, RISE, SWEEP, BEAR, KNEEL, LEARNED }; Learned learned; double learnedMost = 15, calmFor = .5;  /* getting up as it was learned, if this body has that; how long one try may take (s) */ Phase then = CRAWL; bool armsBack() const; void sweep(Phase next);   // SWEEP: an arm lying along its side is brought forward round the outside, since straight forward is through the floor
	 UpGait up; double knee0 = 0; bool stood = false; double unfold = 0; Eigen::Vector2d comSpeed() const; bool useBear = false, early = true; int armsWait = 5, swept = 0; bool handBack() const;  bool fourDown() const; void sit(); bool calmRise = false; double pitch0 = 0, h0 = 0; double leanNow() const; bool shift = false; double stepLean = .4; int stepFoot = -1, lastFoot = 0, inSteps = 0; double stepAt = 0; Eigen::Vector3d stepFrom, stepTo; double bearIn = .03, bearV = .2, up2 = 0, foldH = .62, foldLean = 2.3, foldKnee = 25, bearReach = .3; Eigen::VectorXd bearFold; double handsNear = .3, bearMost = 10, bearTime = 1.4, bearKnee = 1.5, squatP = 0, squatH = 0, calm = 0; Eigen::VectorXd bearQ; bool overFeet(double margin) const; bool getUp(); // UP, RISE: getting to its feet; stood: it made it, and the ordinary balance can take over
	 Eigen::VectorXd gunArm, grabArm; int gunSide = 0;   // SHOOT: prop itself up and point the gun; gunArm is set from outside every tick
	bool shoot(int side); Phase what = OFF; RollGait r, limpRoll; CrawlGait oneArm; bool usingOne = false; int usingWay = 0; CrawlGait both; double legs = 1;   // limpRoll: rolling over when the legs give nothing (legs: share of their strength left); oneArm: the crawl for one arm
	 int turnWay = 0, rollSide = 0, rolls = 0; double chestDown() const; Eigen::Vector2d head() const; double headingError() const; bool steer = true; int only = -1; double oneHold = 0, oneBend = 1, oneLean = 0;   // only: the arm that still works, if just one does
	using Vec = Eigen::VectorXd; MuscleBody &b; CrawlGait g; double phase = 0, t = 0, flipped = 0; Eigen::Vector2d goal{0, 0}; double within = .8; Vec from;
	std::vector<std::string> strange;                                       // joints it has no firmness for: a body with any must not be used
	Crawler(MuscleBody &body); void start(); void stop() { what = OFF; } bool grab(int side); double nearest = 9; Eigen::Vector2d reachFor{0, 0}; bool atSpot = false; int arm = 0; bool grabbed = false, hang = false;                 // lash out along the floor at the goal; nearest: how close the hand came (m)
	void goTo(double x, double y, double stopWithin); void tick(); double facing() const; bool faceDown() const; // facing: where the head points, 0 = -y, like heading
	bool lowPair() const { return A2[0][0] >= 0 && A2[1][0] >= 0; } void lie(Vec &q);                                                      // put it on the floor face down, for tests
	void follow(const Vec &qt, double effort = 1);                         // muscles pull the joints towards a pose, with no idea of balance
private:
	int A[2][7], A2[2][5], L[2][5], S[3]; Vec kp; void set(Vec &q, int j, double deg); void lowToo(Vec &q) const; void pickSide();
};
