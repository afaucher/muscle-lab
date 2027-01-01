// A limb that has come off. The body draws everything but what is past the cut; the loose piece draws only that.
// UV.y says which limb a point belongs to: 1 right arm, 2 left arm, 3 right leg, 4 left leg, 5 head, 6 hips, 7 and 8 a lower pair of arms, 0 trunk. A cut with w = 6 is through the waist: hips, both legs, and the trunk past it.
uniform vec4 sever_at[4];     // rest position of the cut; w = which limb, 0 = none
uniform vec4 sever_dir[4];    // which way the tip of the limb is
uniform float sever_stub = 0.0;   // bones only: how much further the spine sticks out than the flesh, and the hips go whole
uniform int sever_keep = -1;  // -1: the body. Otherwise the cut this piece came off at
float sever_side(int i, vec3 p, float ragged) { return dot(p - sever_at[i].xyz, sever_dir[i].xyz) + ragged; }
// how far inside what is left; below 0 = not there. ragged: some noise in metres
float severed(vec3 p, float limb, float ragged) {
	float left = 1.0;
	for (int i = 0; i < 4; i++) {
		if (sever_at[i].w > 5.5 && sever_at[i].w < 6.5) {
			if (limb > 0.75 && limb < 2.25 || limb > 4.75 && limb < 5.25 || limb > 6.5) { if (i == sever_keep) { return -1.0; } continue; }
			float w = sever_side(i, p, ragged) - sever_stub; if (sever_stub > 0.0 && limb > 5.5) { w = 1.0; }
			left = min(left, i == sever_keep ? w : -w); continue;
		}
		if (sever_at[i].w < 0.5 || abs(limb - sever_at[i].w) > 0.25) { if (i == sever_keep) { return -1.0; } continue; }
		float d = sever_side(i, p, ragged); left = min(left, i == sever_keep ? d : -d);
	}
	return left;
}
