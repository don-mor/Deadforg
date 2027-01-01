shader_type spatial;
render_mode specular_disabled;
#include "res://actors/infected/pose.gdshaderinc"
#include "res://Afterdark/Pressed.gdshaderinc"

uniform bool show_cuts = false;
// The original rig lies along local +Y. Local +Z points up.
// Shared instance data carries the outfit, shoulder and boot supports,
// and a stable pose variation. No clock or active-enemy effects remain.
void vertex() {
	int joint = int(round(UV.x));
	int bone = joint % 20;
	bool crawler = joint / 20 == 3;
	float phase = INSTANCE_CUSTOM.w;
	float glow;
	float hit;
	float cloak;
	vec4 movement = vec4(phase, mod(INSTANCE_CUSTOM.x,64.0), 0.0, 0.0);
	vec2 bind_joint = UV;
	COLOR = CUSTOM0;
	cast_member(VERTEX, NORMAL, COLOR, UV2, bind_joint, movement);
	pose(VERTEX, NORMAL, COLOR, bind_joint, movement, 1.0, glow, hit, cloak);
	if (crawler) {
		VERTEX = vec3(-VERTEX.x, VERTEX.z, VERTEX.y - 0.29);
		NORMAL = vec3(-NORMAL.x, NORMAL.z, NORMAL.y);
	} else {
		float side = (bone >= 7 && bone <= 9) || (bone >= 13 && bone <= 16) ? 1.0 : -1.0;
		float bend = sin(6.283185*phase+side*1.7);
		if (bone == 2 || bone == 3) {
			roll(VERTEX, NORMAL, vec2(0.0,1.52), 0.25*bend);
			hinge(VERTEX, NORMAL, vec2(1.52,0.0), -0.10);
		} else if ((bone >= 4 && bone <= 9) || bone == 16) {
			roll(VERTEX, NORMAL, vec2(side*0.255,1.35), side*(0.47+0.38*bend));
			VERTEX.z -= clamp(1.35-VERTEX.y,0.0,0.6)*0.12;
		} else if (bone >= 10 && bone <= 15) {
			roll(VERTEX, NORMAL, vec2(side*0.11,0.91), side*(0.14+0.13*bend));
			if (bone != 10 && bone != 13) {
				hinge(VERTEX,NORMAL,vec2(0.51,0.0),0.17);
			}
			hinge(VERTEX,NORMAL,vec2(0.91,0.0),-0.09);
		}
		VERTEX.y -= 0.96;
	}
	float support = mix(INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.y, step(0.0,VERTEX.y));
	VERTEX.z += support*smoothstep(0.18,0.82,abs(VERTEX.y));
	float up = length(MODEL_MATRIX[2].xyz);
	float base = MODEL_MATRIX[3].y + dot(VERTEX.xy, vec2(MODEL_MATRIX[0].y, MODEL_MATRIX[1].y));
	VERTEX.z = max(VERTEX.z, (0.008-base)/up);
	int cut = int(floor(INSTANCE_CUSTOM.x/64.0));
	if (show_cuts && cut > 0) {
		int part = bone == 16 ? 3 : (bone >= 4 && bone <= 15 ? (bone-4)/3+2 : (bone==2 || bone==3 ? 1 : 0));
		if (cut == part) { VERTEX = vec3(0.0); }
	}
	// Dead eyes and badges no longer glow.
	COLOR.rgb *= mix(0.76, 0.23, clamp(bind_joint.y,0.0,1.0));
	// The separate moving contact patch does not belong to a resting body.
	if (bone == 19) { VERTEX = vec3(0.0); }
}

void fragment() {
	if (lens_occlusion(VERTEX, FRAGCOORD.xy)) { discard; }
	ALBEDO = output_hue(painted(COLOR,UV2,NORMAL,VIEW));
	ROUGHNESS = 0.94;
}
