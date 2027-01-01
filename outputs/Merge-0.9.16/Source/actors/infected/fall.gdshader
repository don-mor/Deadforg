shader_type spatial;
render_mode specular_disabled;
#include "res://actors/infected/pose.gdshaderinc"

#include "res://Afterdark/Pressed.gdshaderinc"

// Parts share the exact live mesh. The vertex joint tells us which half of
// the cut to draw, and a separate model matrix drives the detached fragment.
instance uniform vec4 start_pose;
instance uniform vec3 pivot;
instance uniform float rest_y;
instance uniform vec4 state; // relaxation, severed group, fragment flag, fade
instance uniform vec3 impact; // pulse strength, damage type, angular wobble
varying float shine;

int group_for(int bone) {
	if (bone == 2 || bone == 3) { return 1; }
	if (bone >= 4 && bone <= 6) { return 2; }
	if ((bone >= 7 && bone <= 9) || bone == 16) { return 3; }
	if (bone >= 10 && bone <= 12) { return 4; }
	if (bone >= 13 && bone <= 15) { return 5; }
	return 0;
}

void vertex() {
	int bone = int(round(UV.x)) % 20;
	int bank = int(round(UV.x)) / 20;
	int group = group_for(bone);
	bool fragment_only = state.z > 0.5;
	bool detached = state.y > 0.5 && group == int(round(state.y));
	float glow;
	float hit;
	float cloak;
	float k = state.x;
	COLOR=CUSTOM0;
	vec2 joint=UV;
	cast_member(VERTEX,NORMAL,COLOR,UV2,joint,start_pose);
	float bind_y = VERTEX.y;
	vec4 motion = start_pose;
	motion.y -= mod(motion.y,2.0) * k;
	motion.z *= 1.0-k;
	motion.w *= 1.0-k;
	pose(VERTEX,NORMAL,COLOR,joint,motion,fragment_only ? 0.0 : k,glow,hit,cloak);
	shine = glow;
	if (fragment_only != detached) {
		// Collapse whole triangles to a point. Vertices are never shared
		// across bones by the procedural face builder.
		VERTEX = vec3(0.0);
	} else {
		float side = group == 2 || group == 4 ? -1.0 : 1.0;
		float wobble = impact.z;
		float limp = sin(floor(start_pose.g*0.5)*2.72 + side*1.44);
		float stagger = cos(floor(start_pose.g*0.5)*1.32 + side*1.41);
		if (bank != 3 && !fragment_only) {
			if (group == 1) {
				roll(VERTEX,NORMAL,vec2(0.0,1.52),0.33*k + wobble);
				hinge(VERTEX,NORMAL,vec2(1.52,0.0),-0.14*k);
			} else if (group == 2 || group == 3) {
				// The arms trail on impact, then drop out to the sides.
				roll(VERTEX,NORMAL,vec2(side*0.255,1.354),side*k*(0.51+0.64*limp+0.8*wobble));
				hinge(VERTEX,NORMAL,vec2(1.354,0.0),k*(0.14+side*0.035)+wobble);
			} else if (group == 4 || group == 5) {
				if (bone != 10 && bone != 13) {
					hinge(VERTEX,NORMAL,vec2(0.505,0.0),0.32*k);
				}
				hinge(VERTEX,NORMAL,vec2(0.905,0.0),(-0.24+side*0.09+stagger*0.25)*k);
				roll(VERTEX,NORMAL,vec2(0.11*side,0.905),side*k*(0.17+0.17*stagger));
			}
		}
		if (bank == 3) {
			// A prone crawler loses support at the elbows.
			VERTEX.y -= k * min(0.31,max(0.0,VERTEX.y - 0.08)*0.74);
			if (group == 1) {
				roll(VERTEX,NORMAL,vec2(0.0,0.25),k*0.67);
			}
		}
		VERTEX -= pivot;
		// Contact patches (hand, boot, pauldrons) have finite support even
		// when bulk angular motion has already stopped.
		float y = (MODEL_MATRIX * vec4(VERTEX,1.0)).y - rest_y;
		vec3 axis = vec3(MODEL_MATRIX[0].y,MODEL_MATRIX[1].y,MODEL_MATRIX[2].y);
		float support = 0.0;
		if (!fragment_only && bank != 3 && group >= 2) {
			// Let the heavier distal part of each limb settle even when
			// the torso has fallen at an angle to the incoming blow.
			float w = group < 4 ? clamp((1.36-bind_y)*1.52,0.0,1.0) :
				clamp((0.90-bind_y)*1.19,0.0,1.0);
			support = k*w*0.72*max(0.0,y-0.084);
		}
		VERTEX += axis * ((max(0.012,y-support)-y)/max(0.001,dot(axis,axis)));
	}
	// The supporting footprint belongs exclusively to the moving batch.
	if (bone == 19) {VERTEX=vec3(0.0);}
}

void fragment() {
	if (lens_occlusion(VERTEX, FRAGCOORD.xy)) { discard; }
	if (state.w > 0.0) {
		float noise = fract(52.982 * fract(dot(FRAGCOORD.xy,vec2(0.06711,0.00584))));
		if (noise < state.w) { discard; }
	}
	vec3 tint = vec3(0.82,0.2,0.06);
	if (impact.y > 3.5) {
		tint = vec3(0.53,0.85,0.18);
	} else if (impact.y > 2.5) {
		tint = vec3(0.61,0.25,1.6);
	} else if (impact.y > 1.5) {
		tint = vec3(0.19,0.8,1.4);
	} else if (impact.y > 0.5) {
		tint = vec3(1.7,0.61,0.09);
	}
	vec3 c=painted(COLOR,UV2,NORMAL,VIEW);
	ALBEDO = output_hue(c * (1.0 - state.x*0.26));
	EMISSION = output_hue(c*(vec3(.038,.044,.061) + vec3(shine * (1.0-state.x))) + tint * impact.x);
	ROUGHNESS = 0.92;
}
