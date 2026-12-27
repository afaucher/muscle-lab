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

	static void prepare(mjModel *m, double mu = .9);                    // collision set-up, once per model
	bool init(const mjModel *model); ~MuscleBody();
	void full(const Vec &qi, double *q);                                // independent joints -> all joints; refreshes gv
	Vec start(Vec q);                                                   // feet flat on the floor, weight just ahead of the ankles
	void tick(const Vec &target, double drop);                          // one control tick (dt); drop lowers the weight, for a crouch
	int jointIndex(const std::string &name) const;                      // position among the independent joints, or -1
private:
	struct Col { int k; int idx[64]; double v[64]; };
	std::vector<Col> C; Mat J, H, Mr; Vec rhs;
	void place(Vec &q); void flat(Vec &q); double low(int g) const; void fwd(const Vec &q);
	double weightAhead();
	void addTask(const Mat &jac, const Vec &acc, double w); Mat reduce(const std::vector<double> &jac, int rows) const;
	void solve(const Vec &b, const Vec &prev, const Vec &ub, int nmus, Vec &out);
};
