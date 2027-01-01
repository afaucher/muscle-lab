// A free-standing body moved only by its muscles, on top of MuJoCo. No Godot in here, so it can be tested alone.
// Each control tick:
//   1. choose joint accelerations that keep the feet planted, the weight over them, the trunk upright and the pose close
//   2. find the muscle activations and floor pushes that produce them (muscles only pull, the floor only pushes)
#pragma once
#include <cstdlib>
#include <mujoco/mujoco.h>
#include <Eigen/Dense>
#include <map>
#include <string>
#include <vector>
#include "touch.h"
struct Gait {                                                            // how it walks; damage changes these. [0] right leg, [1] left leg. All doubles, in this order: add new ones at the END, with a line in gaitInfo
	double width = 0.157, swing[2] = {0.478, 0.476}, both = 0.124;               // metres between feet; seconds a foot is in the air; seconds on both feet
	double maxStep = 0.422, crouch = 0.018, lean = -0.041, lift[2] = {.035, .035}, turn = 0.243; // longest step; metres lower than standing; forward trunk lean (rad); foot lift; most it turns per step (rad)
	double legHold = 0.032;                                                 // how strongly the legs keep to their target pose while stepping
	double speed = 0.485;                                                  // metres a second it tries for
	double swingPull = 40, swingStiff = 473.194, balance = 52.656, upright = 12.064; // how much each aim counts: foot path, its stiffness, weight over the feet, trunk
	double aimRate = 0.408, aimLock = 0.095, unload = 0.025, landing = 0.51;    // how fast the landing spot may change (per tick), when it is fixed (s before landing), how long the foot goes straight up first (s), earliest landing (share of swing)
	double ahead[2] = {1.15, 1.15}, outward[2] = {1.25, 1.25};                       // where the foot lands compared with where theory says: along, across
	double copEdge = .008, heightHold = 35.858, hipDrop = 0, footPush = 90;  // keep the pressure this far inside the foot; hold height; let the trunk tip over the standing leg (rad); most the foot is accelerated (m/s2)
	double pelvisHold = 15, pelvisStiff = 60;                            // keep the pelvis level and facing the way it walks
	double loadFirst = .6;                                               // before a foot lifts, the other must carry this share of the weight (waits up to 0.2 s)
	double stepEdge = .012;                                              // take a step once the body is headed this close to the edge of its feet (m)
	double backStep = .32, backLean = 1.1;                               // longest step backwards (m); how far it bends forward for one (rad per m)
	double economy = .03;                                                // how much it minds using muscle
	double straight[2] = {0, 0}, tall[2] = {0, 0}, sway[2] = {0, 0}, bend[2] = {0, 0}, toePress[2] = {0, 0}; // while this leg takes the weight: lock its knee (0-1); stand taller on it (m); tip the trunk over it, bend forward (rad); press towards the toes (m)
	double whole = 0, strict = 1.5;                                      // above .5: choose movement and muscles together, so missing muscles are planned around (costs about twice the time)
	double reach[2] = {1, 1};                                            // each leg's share of the step: 0 brings that foot level with the other and no further
	double noHeel[2] = {0, 0};                                           // keep the pressure off this much of the heel (m): with it in front of the knee, the knee cannot fold
	double level = 3;                                                     // how much keeping its height counts, against the pull of the swinging foot: low, and it pops up at each step
	double arc = .11;                                                      // most it turns per step while walking on (rad)
	static const int N = 53; double *data() { return &width; } const double *data() const { return &width; }
};
struct GaitInfo { const char *name; double lo, hi, step; };
struct RunGait {                                                          // how it runs: springs off one leg, flies, lands on the other. All doubles, add new ones at the END, with a line in strideInfo
	double stance = 0.2664, flight = 0.1099, speed = 2.379, build = 1.753;             // seconds on a foot; seconds in the air; metres a second; how fast it gets there (m/s2)
	double width = 0.1348, brake = 0.22, ahead = 0.8379, side = 0.9233;                    // metres between the feet; how far a foot is put out against being too fast (m per m/s); landing spot compared with theory, along and across
	double lift = 0.18, crouch = 0.05, lean = 0.22, copFrom = -0.02098, copTo = 0.06119; // height of the foot as it is brought through; metres lower than standing; lean; where on the foot it presses, from landing to push-off
	double balance = 196.7, height = 213.3, upright = 5.831, pelvisHold = 12.74, legHold = 0.003; // how much each counts
	double swingPull = 66.3, swingStiff = 594.1, footPush = 218.1, spring = 55.49, economy = 0.0233, strict = 3.433, turn = 0.1565, peak = 0.4302, fold = 1.39, foldHold = 0.3781, landKnee = 0.2494, footTurn = 5.204, heelDown = 4.008, quick = 0.9457, footFlat = 8, untwist = 20, unroll = 0, untwistRate = 10, armHold = 0.1, push = .5, reachBack = .35, toe = .05, drive = 1.5, leanIn = .15, copyLegs = 0, copyArms = 0, copyTrunk = 0, copyStiff = 260, copyLand = 1, cruise = 1.05, ease = .5;   // quick: how far it reckons with muscles pulling less the faster they shorten
	 // push, reachBack, toe: how far above its present speed it may aim, how much of that goes into landing the foot further back, how much into pressing towards the toes. drive: how hard it pushes off to gain speed (m/s2 per m/s it is short); leanIn: how far it leans into that (rad per m/s). copy*: how closely legs, arms and trunk follow a recorded stride (data/run_ref.txt), how stiffly, and the row in which its foot lands. cruise: what `ahead` becomes once he is up to speed, eased over this many m/s below it. Foot path; vertical stiffness; muscle use; turn per stride (rad); when in its flight the foot is highest
	static const int N = 49; double *data() { return &stance; } const double *data() const { return &stance; }
}; extern const GaitInfo strideInfo[RunGait::N];
inline Gait saving() { Gait g; g.swing[0] = g.swing[1] = .32; g.balance = 150; g.upright = 3; g.pelvisHold = 4; g.crouch = .04; return g; }  // the first step after a shove: quick, and balance matters more than posture
inline Gait recovery() { Gait g = saving(); g.swing[0] = g.swing[1] = .2; g.lift[0] = g.lift[1] = .07; g.footPush = 250; g.balance = 400; g.backStep = .6; return g; }  // catching itself: long steps, the foot well clear of the floor, and quick (swing: the quickest it can)
// Coming to a stop out of a run, short of a certain spot: a few strides of slowing down, then long planted steps out in front, then standing. The strides and the steps have settings of their own, and:
// how hard it brakes on paper (m/s2) and how much sooner than that it starts (m); the slowest it asks for; below which speed the planted steps take over; how uneven it may be then (m/s sideways); how fast the
// speed it asks for may drop; how far it walks on; how hard it may push back (m/s2); how much of being too fast goes into putting the foot out in front
struct StopGait { RunGait stride; Gait step = saving(); double begin = 1, early = .6, least = .3, toWalk = .55, even = .2, drop = 2.2, walkOut = 0, cap = 2, fore = .6; static const int N = 51; double *at(int i); void set(const double *x); void get(double *x) { for (int i = 0; i < N; i++) x[i] = *at(i); } }; extern const GaitInfo stopInfo[StopGait::N];
extern const GaitInfo gaitInfo[Gait::N];
struct MuscleBody {
	using Vec = Eigen::VectorXd; using Mat = Eigen::MatrixXd; using V3 = Eigen::Vector3d; using M3 = Eigen::Matrix3d;
	const mjModel *m = nullptr; mjData *d = nullptr, *x = nullptr;      // x: scratch copy for "what would happen if" questions
	double dt = .01, mu = .9, effort = 1e-3, smooth = 3e-3, kcp = 1.2, edge = .03; int sub = 5;
	int nv = 0, nu = 0, n = 0;                                          // joints, muscles, independent joints
	std::vector<int> ind, col; Vec gv;                                 // each joint follows one independent joint: col, times gv
	std::vector<int> dep;                                               // coupling that drives a joint, or -1
	std::vector<int> foot; int bTorso = 0, bHead = 0, bCal[2] = {0, 0}, bTal[2] = {0, 0}, rootOf[6];
	std::vector<char> isRoot;
	V3 reel = V3::Zero(); void hit(const V3 &at, const V3 &dir, double Ns); // a reflex, not a decision: the trunk is thrown the way the shot turns it, and the stride breaks while it lasts
	Vec stun;                                                           // per muscle: 0..1 of its strength knocked out for a moment by a hit
	Vec health, seized, a;                                              // per muscle: 1 = whole, 0 = torn; locked fully on; wanted activation
	Vec qr, y; V3 com0, support; M3 torso0; V3 feetP[2]; M3 feetR[2]; double lo[2], hi[2];
	V3 comerr = V3::Zero(); double floorN = 0, worst = 0; int iters = 0; bool active = true;
	bool hands = false; Eigen::Vector3d handP[4]; Eigen::Matrix3d bearR; int bHandB[4] = {-1, -1, -1, -1}; std::vector<int> handG[4]; bool lowHands = false, handFree[4] = {false, false, false, false}; int nHands() const { return lowHands ? 4 : 2; } double handHold = 1, bearPull = 14, bearDamp = 7; void bear();   // folded over with the hands on the floor too: weight is brought back over the feet before they let go
	// following a recorded movement on the floor, leaning on whatever touches it: hands, knees, toes
	struct Track { bool on = false; Vec q, v; M3 pelvis, torso; double height = 0, joints = 1.2, stiff = 90, damp = 16, trunk = 8, up = 12, across = 25, stick = 25, edge = .02; Eigen::Vector2d target{0, 0}; std::vector<char> leave, keep; std::map<int, V3> anchor; std::vector<std::pair<int, int>> points; Vec lack, was; double learn = 4; double stops = 30; int foot = -1; V3 footAt, footVel; double footPull = 40; int touching = 0; double error = 0; } track; void trackTasks(const V3 &com, const V3 &vc, const Mat &Jcom); std::vector<int> bodyGeoms; std::vector<Eigen::Vector2d> stops;
	Touch touch;                                                         // arms against head and trunk; walls and crates
	struct Push { int body; V3 f; V3 at; double left; }; std::vector<Push> pushes; // a shove or a bullet's kick, for a short time

	// ---- stepping
	StopGait stopper; enum Mode { STAND, SHIFT, SWING, DOUBLE, FLY }; Mode mode = STAND; Gait gait, rescue = recovery(); bool whole = true; bool catching = false; int rescueSteps = 9; bool useBare = false; bool gathering = false; int gathered = 0; const Gait &now() const { return gathering ? stopper.step : catching ? rescue : gait; } // rescue: settings for the steps that save it after a shove
	 bool autostep = true;    // autostep: take a step when a shove would topple it
	RunGait stride; bool wantRun = false, run = false; double pace = 0, runZ = 0; V3 runAcc = V3::Zero(), ar[2], av[2], aa[2]; double since[2] = {0, 0}; int strides = 0; void startRun(const V3 &com, const V3 &vc); void planRun(const V3 &com, const V3 &vc); void touchDown(int k, const V3 &com, const V3 &vc);   // running: a foot in the air each, or both
	double heading = 0, clock = 0, speed = 0; int sw = 0, steps = 0; bool going = false, moved = false; Eigen::Vector2d goal{0, 0}; double arrive = .4; // clock: seconds into this phase; sw: the foot in the air
	bool plant[2] = {true, true}; Vec resid, asked, jointAcc, vigour; double runBrake = 1.2, runLeast = .3, runToWalk = .55, walkOut = 1, runEven = .2; int slowing = 0; std::vector<Vec> ref; Vec refMean; double refSpeed = 2.75; bool learnRun(const char *file); double refRow() const; Vec refAt(double row) const; double runLeaning = 0, tipped = 0; RunGait cruising; double gatherFrom = .02, gatherEdge = .012; double steady = 9; bool canStop = false, charging = false, stopping = false; double slowed = 0; void endStop() { stopping = gathering = false; gathered = 0; } std::vector<double> stopWith; void setRun(const RunGait &g) { cruising = g; if (!stopping) stride = g; if (stopWith.size()) setStop(stopWith.data()); } void setStop(const double *x) { std::vector<double> y(x, x + StopGait::N); stopWith = y; stopper.stride = cruising; stopper.set(stopWith.data()); canStop = true; }      // whatever stopping has no opinion of its own on stays as he runs   // tipped: shoulders tilted to one side while standing (rad, + = right shoulder up)
	 Eigen::Vector2d footAim{0, 0}, copWant{0, 0};
	void walkTo(double x, double y, double metresPerSecond = 0, double stopWithin = .4); void turnTo(double x, double y); bool onSpot = false; void stop(); Eigen::Vector2d where() const; const char *phase() const;

	// ---- arms and anything else that wants a say in the plan
	struct Extra { virtual ~Extra() {} virtual void tasks(MuscleBody &b) = 0; }; Extra *extra = nullptr; Vec hold; double tremor = 0, guard = 1, limpArm = .013; Vec noise, wish; unsigned shaky = 7; friend struct Arms; friend struct Crawler; // hold: per joint, how strongly it keeps to the target pose (1 = as usual)

	double offLine(double to) const;                                    // how far the hips must turn to face `to`, + to the left
	static void prepare(mjModel *m, double mu = .9);                    // collision set-up, once per model
	const mjModel *given = nullptr; mjModel own; std::vector<int> condims; bool gripping = false; void grip(bool twist); void reweighed() { own.stat = given->stat; }      // the model it was given, all shared but how its feet touch the floor
	bool begun = false; bool init(const mjModel *model); ~MuscleBody();
	void full(const Vec &qi, double *q);                                // independent joints -> all joints; refreshes gv
	Vec start(Vec q);                                                   // feet flat on the floor, weight just ahead of the ankles
	void tick(const Vec &target, double drop);                          // one control tick (dt); drop lowers the weight, for a crouch
	int jointIndex(const std::string &name) const;                      // position among the independent joints, or -1
	bool down() const { return d->subtree_com[2] < .55; }                 // on the floor (weight below 55 cm); use this rather than comerr once it can step
	double footLoad(int k) const; Eigen::Vector2d footCentre(int k) const { return centre(k); }
	V3 footPath() const { return sr; }
	double standHold = .3;           // once it has moved its feet, how strongly the legs keep to the standing pose
	double riseHold = .2; Vec stance; double stanceRate = .01;
	double turnLen = .9, turnFrom = .1, pivotAt = .5, turnBig = .18, turnStop = 1; bool pivot = false;   // turning right round: smaller turns per step (rad), and no striding while it is more than this far off
	int gather = 0, gatherSteps = 2; // steps on the spot to bring its feet together, after getting up
	double riseMost = 8, riseDamp = 1.9;
	double pitch = 0, tall = 0;                                          // standing: trunk leans forward by this (rad); height of the weight if not 0 (m). For getting up out of a squat
	Vec squat(double knee, double &pitchOut, double &height);            // a balanced squat with this much knee bend (rad)
	void adopt();                                                        // take over from wherever the body is now: feet stay where they are and it stands on them
	void step();                                                         // one step of the physics, with the shoves and touches of the moment
	void drive();                                                        // run the physics for one tick on the activations already chosen
public:   // (for the tests)
	using V2 = Eigen::Vector2d; V2 offC[2], boxLo[2], boxHi[2]; M3 flatR[2]; V3 thrown{0, 0, 0}; double swayed = 0, bent = 0; int knee[2] = {-1, -1}; int bare = 0, caught = 0; double tilt = 0, flatZ = 0, comZ = 0, len = 0, swT = 0, copT = 0; V3 sr, sv, sa; V2 cop0{0, 0}, cop1{0, 0}; double aimYaw = 0;
	V2 centre(int k) const; void corners(int k, std::vector<V2> &p, double margin) const; V2 capture(const V3 &com, const V3 &vc, double w) const; bool sound() const; double kneeHas[2] = {1, 1}; V2 falling(const V3 &com, const V3 &vc, double w); V2 usedTo[2][2] = {{V2(0, 0), V2(0, 0)}, {V2(0, 0), V2(0, 0)}};      // its usual turning over, for each foot in the air and on landing
	void plan(const V3 &com, const V3 &vc, double w); void lift(int k); void land(); bool shouldStep(const V3 &com, const V3 &vc, double w);
	// Pushed, it weighs up what each choice leads to: foot -1 stays as it is, 0 or 1 steps with that foot, down again after secs. off: how far outside its feet it will be falling by then (m)
	struct Choice { int foot = -1; double secs = 0, off = 0; }; Choice ifStay(const V2 &xi, double w) const, ifStep(int k, const V2 &xi, double w, double gone = 0) const, choose(const V2 &xi, double w) const; bool swapped = false, hurried = false; void settle(const V3 &com);
	struct Col { int k; int idx[64]; double v[64]; };
	std::vector<Col> C; Mat J, H, Mr; Vec rhs;
	void place(Vec &q); void flat(Vec &q); double low(int g) const; void fwd(const Vec &q);
	double weightAhead();
	void addTask(const Mat &jac, const Vec &acc, double w); Mat reduce(const std::vector<double> &jac, int rows) const;
	int bPelvis = 0; M3 pelvis0; int footSide(int geom) const; std::vector<char> legJ;
	Vec grounded(const Vec &bias, const std::vector<Col> &floor); Vec lamF, yw; void solveWhole(Vec rest, const double *stillBias);
	void solve(const Vec &b, const Vec &prev, const Vec &ub, int nmus, Vec &out);
};
// Cut in two at the waist: hips, legs and the lowest of the spine weigh and touch nothing any more. Returns the muscles that ran across the cut or lay past it
void unpair(mjModel *m, const std::vector<char> &gone);
std::vector<int> halveModel(mjModel *m, mjData *scratch, std::vector<char> &gone);

