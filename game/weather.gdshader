shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform float elapsed;
uniform int kind;
uniform vec3 tint : source_color;
uniform float breeze;
uniform vec4 hollows;

varying float opacity;

void vertex() {
	// Stable world-space paths wrap around the runner as the camera moves.
	vec3 box = vec3(36.0, 21.0, 42.0);
	vec3 origin = MODEL_MATRIX[3].xyz;
	float phase = INSTANCE_CUSTOM.w * 6.283185;
	float t = elapsed + phase;
	vec3 pos = INSTANCE_CUSTOM.xyz * box;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	float size = 0.055 + 0.065 * INSTANCE_CUSTOM.w;
	float alpha = 0.85;
	if (kind == 1) {
		// Rain streaks follow the fall direction, including the crosswind.
		pos += vec3(breeze, -17.0 - 6.0 * INSTANCE_CUSTOM.w, 0.0) * elapsed;
		right *= 0.034;
		up = vec3(-breeze * 0.026, 0.52, 0.0);
		alpha = 0.70;
	} else if (kind == 2) {
		pos += vec3(elapsed * breeze + sin(t * 1.7), -elapsed * (1.7 + INSTANCE_CUSTOM.w), cos(t));
		right *= size * 0.85;
		up *= size * 0.85;
	} else if (kind == 3) {
		pos += vec3(sin(t * 0.9), sin(phase * 2.0 + t * 1.3), cos(t * 0.8)) * 0.95;
		right *= 0.36;
		up *= 0.36;
		alpha = 0.55 + 0.45 * sin(phase + elapsed * (1.3 + INSTANCE_CUSTOM.w));
	} else {
		float gust = breeze * (elapsed + 0.47 * sin(elapsed * 1.8));
		pos += vec3(gust + 1.6 * sin(t), -elapsed * 1.55 + 0.45 * sin(t * 1.4), cos(t));
		float spin = t * 2.1;
		vec3 axis = right * cos(spin) + up * sin(spin);
		up = (up * cos(spin) - right * sin(spin)) * size * cos(t * 2.8);
		right = axis * size * 1.9;
	}
	vec3 offset = mod(pos - origin + box * 0.5, box) - box * 0.5;
	float distance_to_eye = length(origin + offset - CAMERA_POSITION_WORLD);
	float d = -(origin.z + offset.z);
	// Fade before a trunk entrance and near the lens so particles never block a jump.
	float shelter = smoothstep(hollows.x - 1.5, hollows.x, d) - smoothstep(hollows.y, hollows.y + 1.5, d);
	shelter += smoothstep(hollows.z - 1.5, hollows.z, d) - smoothstep(hollows.w, hollows.w + 1.5, d);
	opacity = alpha * (1.0 - shelter) * smoothstep(1.3, 3.4, distance_to_eye);
	opacity *= 1.0 - smoothstep(12.0, 18.0, distance_to_eye);
	VERTEX = offset + right * VERTEX.x + up * VERTEX.y;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float mask = 1.0 - smoothstep(0.5, 1.0, r);
	if (kind == 0) {
		mask = 1.0 - smoothstep(0.78, 1.0, dot(abs(UV - 0.5), vec2(2.0)));
	} else if (kind == 1) {
		mask = 1.0 - abs(UV.y - 0.5) * 2.0;
	} else if (kind == 3) {
		mask = 1.0 - smoothstep(0.09, 0.25, r) + 0.36 * (1.0 - smoothstep(0.0, 1.0, r));
	}
	ALBEDO = tint;
	ALPHA = clamp(opacity * mask, 0.0, 1.0);
}
