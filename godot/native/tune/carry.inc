// The way demons carry their arms in the game (scripts/menace.gd, data/styles.json), so that they practise with them as they are there. The first is for running.
static const double CARRY[][14] = {      // raise forward, up, turn, elbow, palm, swing: right, then left; wander, twist
	{70, 52, 10, 70, 45, 9, 70, 52, 10, 70, 45, 9, 5, 4},   // hurrying
	{80, 74, 10, 28, 55, 4, 78, 66, 10, 40, 55, 4, 7, 3},   // reach
	{82, 78, 8, 22, 60, 3, 30, 14, 0, 18, 20, 9, 8, 6},   // one arm out
	{55, 16, 5, 22, 25, 17, 55, 16, 5, 26, 25, 17, 5, 7},   // loose
	{12, 48, 25, 58, 35, 7, 12, 48, 25, 58, 35, 7, 9, 5},   // claws wide
	{95, 38, 70, 105, 40, 2, 70, 34, 5, 48, 40, 11, 5, 5},   // clutching
	{58, 40, 12, 92, 40, 6, 58, 40, 12, 88, 40, 6, 6, 4},   // stalking
};
struct GameArms {
	int now = 0; double cur[12] = {0}, from[12] = {0}, mix = 1, beat = 0, seed = 0, t = 0, jerkAt = 1, jerkSize = 0, share = 0; int jerkZ = 0, steps = 0; bool first = true;
	void pick(int k) { std::copy(cur, cur + 12, from); now = k; mix = 0; }
	void step(MuscleBody &b, VectorXd &q, double dt, double D, mt19937 &rng) {
		uniform_real_distribution<double> u; auto smooth = [](double x) { x = min(1., max(0., x)); return x * x * (3 - 2 * x); }; const double *s = CARRY[now], R = 57.3; t += dt; if (first) { first = false; std::copy(s, s + 12, from); std::copy(s, s + 12, cur); mix = 1; seed = 100 * u(rng); jerkAt = t + 1.2 + 3 * u(rng); }
		mix = min(1., mix + dt / 2.2); double m = smooth(mix), to = b.sw == 0 ? 1 : -1; calm = b.run || b.gathering ? .6 : max(0., calm - dt); low += b.run ? 2 * dt : calm > 0 ? 1.2 * dt : -1.2 * dt; low = min(1., max(0., low)); static const double LOW[6] = {60, 10, 0, 45, 15, 8}; const double down = smooth(low);      // as in menace.gd: carried low until it stands
		 beat += min(3.4 * dt, max(-3.4 * dt, to - beat)); share = min(1., share + 1.5 * dt); double sh = smooth(share);
		if (t > jerkAt) { jerkAt = t + 1.2 + 3.3 * u(rng); steps = 1; jerkZ = u(rng) < .5; jerkSize = 8 + 16 * u(rng); jerkT = t; } double near_ = min(1., max(0., (1.9 - D) / .9)), tw = t + seed, w = s[12] * (1 - .7 * down);
		for (int z = 0; z < 2; z++) { double *c0 = cur + 6 * z, c[6], side = z ? -1 : 1, ph = z ? 2.3 : 0; for (int k = 0; k < 6; k++) { c0[k] = from[6 * z + k] + m * (s[6 * z + k] - from[6 * z + k]); c[k] = c0[k] + down * (LOW[k] - c0[k]); }
			double up = c[1] + w * sin(tw * 1.1 + ph) + w * .6 * sin(tw * 2.7 + ph * 2), pl = c[0] + w * sin(tw * .9 + ph * 1.7), el = c[3] + w * 1.2 * sin(tw * 1.6 + ph); up += c[5] * side * beat; el += .5 * c[5] * (1 + side * beat);
			if (jerkZ == z && t - jerkT < .5) { double j = sin((t - jerkT) / .5 * M_PI) * jerkSize; el += j; up += .4 * j; } double r = near_ * (1 - down) * ((z == 0) == (int(seed) % 2 == 0) ? 1 : .55); up += (80 - up) * r; el += (32 - el) * r; pl += (78 - pl) * r;
			const char *N[5] = {"shoulder_elv", "elv_angle", "elbow_flexion", "shoulder_rot", "pro_sup"}; double v[5] = {up, pl, el, c[2], c[4]}, v0[5] = {8, 60, 12, 0, 0}; const string e = z ? "_l" : "_r"; for (int k = 0; k < 5; k++) { int j = b.jointIndex(N[k] + e); if (j >= 0) q[j] = (v0[k] + sh * (v[k] - v0[k])) / R; }
			const char *L[3] = {"knee_angle", "hip_flexion", "ankle_angle"}; const double l[3] = {10, 6, 5}; for (int k = 0; k < 3; k++) { int j = b.jointIndex(L[k] + e); if (j >= 0) q[j] = l[k] / R; } }
		int a = b.jointIndex("axial_rotation"), lb = b.jointIndex("lat_bending"); if (a >= 0) q[a] = sh * s[13] * beat * .8 / R; if (lb >= 0) q[lb] = sh * 2 * sin(tw * .7) / R;
	}
	double jerkT = -9, low = 0, calm = 0;
};
