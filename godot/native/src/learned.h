// Getting up as it was learned on the graphics card (lab/learn): a small network looks at the body 50 times a second and says where the joints
// should be, and every muscle pulls by reflex if it is longer than it would be there, or is being stretched. No balance rules in here: it learned them.
// It only fits the body it was trained on; the file (getup.bin, written by "getup.py give") names the joints, and is refused if they do not match.
#pragma once
#include "muscle_body.h"
struct Learned {
	bool load(const char *file, const MuscleBody &b); bool ready = false; std::string why;                  // why: what was wrong with the file
	void begin(); void tick(MuscleBody &b);                                  // one control tick (b.dt), physics and all
	bool standing(const MuscleBody &b) const;                                // on its feet, upright, its weight over them and slow
	double calm = 0, t = 0;                                                  // how long it has been standing so, and since it began (s)
	Eigen::VectorXf seen, wish;                                              // what the network saw and said last (for tests)
private:
	void look(const MuscleBody &b); int n = 0; double tall = 0; std::vector<int> led, limbs; int bPelvis = 0; std::vector<char> joint;
	Eigen::VectorXd stand, base, reach, lo, hi, goal; Eigen::VectorXf mean, dev; Eigen::Matrix3d X0, P0; Eigen::MatrixXf W[3]; Eigen::VectorXf B[3]; double kp = 5, kd = .35, rest = .02;
};
