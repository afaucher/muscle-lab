// What can this body still do? Worked out from the muscles that are left, with no rules about particular muscles.
#pragma once
#include "muscle_body.h"
struct Abilities { double leg[2], step[2], reach[2], swing[2], grip[2], upright;      // 0..1 against the unhurt body
	double support[2], lift[2], side[2], squeeze[2], trunk; };                           // body weights held on one leg; newtons at the hand, up and across; newtons of grip; times its own weight held at a 20 degree lean
void measureWhole(const mjModel *m, const std::vector<double> &stand);                   // once, before any demon: what an unhurt, empty-handed body can do
Abilities unhurt(MuscleBody &b); bool measureSome(MuscleBody &b, int &at, Abilities &part, Abilities &out);   // the same measuring, a thirteenth at a time; true when done
Abilities measure(MuscleBody &b);                                                       // call only while the body's physics is idle
