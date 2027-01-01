// What can this body still do? Worked out from the muscles that are left, with no rules about particular muscles.
#pragma once
#include "muscle_body.h"
struct Abilities { double leg[2], step[2], reach[4], swing[4], grip[4], upright;      // 0..1 against the unhurt body
	double support[2], lift[4], side[4], squeeze[2], trunk; int arms; };                           // body weights held on one leg; newtons at the hand, up and across; newtons of grip; times its own weight held at a 20 degree lean
void measureWhole(const mjModel *m, const std::vector<double> &stand);                   // once, before any demon: what an unhurt, empty-handed body can do
Abilities unhurt(MuscleBody &b); bool measureSome(MuscleBody &b, int &at, Abilities &part, Abilities &out);   // the same measuring, a thirteenth at a time (a little more with four arms: the third and fourth are the lower pair); true when done
Abilities measure(MuscleBody &b);                                                       // call only while the body's physics is idle
