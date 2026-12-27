// What stops a body besides the floor: its own arms against its head and trunk, and the walls and crates around it.
// Soft pushes worked out between simple capsules, outside MuJoCo's own contacts, so the controller's view of the floor stays as it was.
#pragma once
#include <mujoco/mujoco.h>
#include <Eigen/Dense>
#include <vector>
struct Solid { Eigen::Vector3d at, half; Eigen::Matrix3d R; bool round = false; };          // a box, or an upright drum (half = radius, radius, half height)
struct Touch {
	using V3 = Eigen::Vector3d; using M3 = Eigen::Matrix3d;
	struct Cap { int body; V3 a, b; double r, stiff; V3 A, B; };                             // ends in the body's own axes, then in the world
	std::vector<Cap> caps; std::vector<std::pair<int, int>> pairs; int trunkFrom = 0; std::vector<Solid> solids; bool self = true, trunkToo = true; double hardest = 0, wall = 0;
	void init(const mjModel *m);
	void push(const mjModel *m, mjData *d);                                                // adds to qfrc_applied
};
