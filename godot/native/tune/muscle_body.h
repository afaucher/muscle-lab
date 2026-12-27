// A free-standing body moved only by its muscles, on top of MuJoCo. No Godot in here, so it can be tested alone.
// Each control tick:
//   1. choose joint accelerations that keep the feet planted, the weight over them, the trunk upright and the pose close
//   2. find the muscle activations and floor pushes that produce them (muscles only pull, the floor only pushes)
#pragma once
#include <mujoco/mujoco.h>
#include <Eigen/Dense>
#include <map>
#include <string>
#include <vector>
struct Gait {                                                            // how it walks; damage changes these. [0] right leg, [1] left leg. All doubles, in this order: add new ones at the END, with a line in gaitInfo
	double width = .17, swing[2] = {.45, .45}, both = .16;               // metres between feet; seconds a foot is in the air; seconds on both feet
	double maxStep = .42, crouch = .035, lean = 0, lift[2] = {.045, .045}, turn = .25; // longest step; metres lower than standing; forward trunk lean (rad); foot lift; most it turns per step (rad)
	double legHold = .1;                                                 // how strongly the legs keep to their target pose while stepping
	double speed = .45;                                                  // metres a second it tries for
	double swingPull = 100, swingStiff = 400, balance = 60, upright = 8; // how much each aim counts: foot path, its stiffness, weight over the feet, trunk
	double aimRate = .35, aimLock = .06, unload = .04, landing = .55;    // how fast the landing spot may change (per tick), when it is fixed (s before landing), how long the foot goes straight up first (s), earliest landing (share of swing)
	double ahead[2] = {1, 1}, outward[2] = {1, 1};                       // where the foot lands compared with where theory says: along, across
	double copEdge = .008, heightHold = 40, hipDrop = 0, footPush = 90;  // keep the pressure this far inside the foot; hold height; let the trunk tip over the standing leg (rad); most the foot is accelerated (m/s2)
	double pelvisHold = 15, pelvisStiff = 60;                            // keep the pelvis level and facing the way it walks
	double spare[2] = {0, 0};
	static const int N = 32; double *data() { return &width; } const double *data() const { return &width; }
};
struct GaitInfo { const char *name; double lo, hi, step; }; extern const GaitInfo gaitInfo[Gait::N];
struct MuscleBody {
	using Vec = Eigen::VectorXd; using Mat = Eigen::MatrixXd; using V3 = Eigen::Vector3d; using M3 = Eigen::Matrix3d;
	const mjModel *m = nullptr; mjData *d = nullptr, *x = nullptr;      // x: scratch copy for "what would happen if" questions
	double dt = .01, mu = .9, effort = 1e-3, smooth = 3e-3, kcp = 1.2, edge = .03; int sub = 5;
	int nv = 0, nu = 0, n = 0;                                          // joints, muscles, independent joints
	std::vector<int> ind, col; Vec gv;                                 // each joint follows one independent joint: col, times gv
	std::vector<int> dep;                                               // coupling that drives a joint, or -1
	std::vector<int> foot; int bTorso = 0, bHead = 0, bCal[2] = {0, 0}, bTal[2] = {0, 0}, rootOf[6];
	std::vector<char> isRoot;
	Vec health, seized, a;                                              // per muscle: 1 = whole, 0 = torn; locked fully on; wanted activation
	Vec qr, y; V3 com0, support; M3 torso0; V3 feetP[2]; M3 feetR[2]; double lo[2], hi[2];
	V3 comerr = V3::Zero(); double floorN = 0, worst = 0; int iters = 0; bool active = true;
	struct Push { int body; V3 f; V3 at; double left; }; std::vector<Push> pushes; // a shove or a bullet's kick, for a short time

	// ---- stepping
	enum Mode { STAND, SHIFT, SWING, DOUBLE }; Mode mode = STAND; Gait gait; bool autostep = true;   // autostep: take a step when a shove would topple it
	double heading = 0, clock = 0, speed = 0; int sw = 0, steps = 0; bool going = false, moved = false; Eigen::Vector2d goal{0, 0}; double arrive = .4; // clock: seconds into this phase; sw: the foot in the air
	bool plant[2] = {true, true}; Vec resid, asked, jointAcc; Eigen::Vector2d footAim{0, 0}, copWant{0, 0};
	void walkTo(double x, double y, double metresPerSecond = 0, double stopWithin = .4); void stop(); Eigen::Vector2d where() const; const char *phase() const;

	static void prepare(mjModel *m, double mu = .9);                    // collision set-up, once per model
	bool init(const mjModel *model); ~MuscleBody();
	void full(const Vec &qi, double *q);                                // independent joints -> all joints; refreshes gv
	Vec start(Vec q);                                                   // feet flat on the floor, weight just ahead of the ankles
	void tick(const Vec &target, double drop);                          // one control tick (dt); drop lowers the weight, for a crouch
	int jointIndex(const std::string &name) const;                      // position among the independent joints, or -1
	double footLoad(int k) const; Eigen::Vector2d footCentre(int k) const { return centre(k); }
private:
	using V2 = Eigen::Vector2d; V2 offC[2], boxLo[2], boxHi[2]; M3 flatR[2]; double flatZ = 0, comZ = 0, len = 0, swT = 0, copT = 0; V3 sr, sv, sa; V2 cop0{0, 0}, cop1{0, 0}; double aimYaw = 0;
	V2 centre(int k) const; void corners(int k, std::vector<V2> &p, double margin) const; V2 capture(const V3 &com, const V3 &vc, double w) const;
	void plan(const V3 &com, const V3 &vc, double w); void lift(int k); void land(); bool shouldStep(const V3 &com, const V3 &vc, double w); void settle(const V3 &com);
	struct Col { int k; int idx[64]; double v[64]; };
	std::vector<Col> C; Mat J, H, Mr; Vec rhs;
	void place(Vec &q); void flat(Vec &q); double low(int g) const; void fwd(const Vec &q);
	double weightAhead();
	void addTask(const Mat &jac, const Vec &acc, double w); Mat reduce(const std::vector<double> &jac, int rows) const;
	int bPelvis = 0; M3 pelvis0; int footSide(int geom) const; std::vector<char> legJ;
	Vec grounded(const Vec &bias, const std::vector<Col> &floor); Vec lamF;
	void solve(const Vec &b, const Vec &prev, const Vec &ub, int nmus, Vec &out);
};
