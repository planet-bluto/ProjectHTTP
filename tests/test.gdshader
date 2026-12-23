shader_type spatial;

render_mode blend_mix, diffuse_toon, ambient_light_disabled, cull_disabled;
//render_mode ambient_light_disabled, unshaded;

uniform float LIGHT_SENSITIVITY: hint_range(-1.0, 1.0) = 0.0;
uniform float wrap: hint_range(0, 1.0) = 0.0;
uniform bool use_shadows = true;

uniform sampler2D swatch_base: source_color, filter_nearest;
uniform sampler2D swatch_shade: source_color, filter_nearest;

uniform sampler2D swatch_normal: source_color, filter_nearest;

uniform float uv1_blend_sharpness : hint_range(0.0, 150.0, 0.001);
varying vec3 uv1_power_normal;
varying vec3 uv1_triplanar_pos;
varying vec3 uv1_triplanar_normal_map_pos;

uniform vec3 uv1_scale;
uniform vec3 uv1_offset;

float precision(float val, int prec) {
	float precision = pow(10.0, float(prec));
	return floor(val*precision)/precision;
}

vec3 hexToVec(int hex) {
	float rValue = float(hex / 256 / 256);
	float gValue = float(hex / 256 - int(rValue * 256.0));
	float bValue = float(hex - int(rValue * 256.0 * 256.0) - int(gValue * 256.0));
	return vec3(rValue / 255.0, gValue / 255.0, bValue / 255.0);
}

bool color_enough(vec3 from_color, vec3 to_color) {
	float leniency = 0.01f;
	int scale = 255;
//	from_color *= float(scale);
//	to_color /= float(scale);
	return (all(greaterThanEqual(from_color, (to_color-leniency))) && all(lessThanEqual(from_color, (to_color+leniency))));
}

void vertex() {
	vec3 normal = MODEL_NORMAL_MATRIX * NORMAL;

	mat4 noRotationModelMatrix = mat4(1.0);
	noRotationModelMatrix[3] = MODEL_MATRIX[3];
	//vec3 scaleFactors = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	//noRotationModelMatrix = (noRotationModelMatrix, scaleFactors);

	// UV1 Triplanar: Enabled (with World Triplanar)
	uv1_power_normal = pow(abs(normal), vec3(uv1_blend_sharpness));
	uv1_triplanar_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz * uv1_scale + uv1_offset;
	uv1_triplanar_normal_map_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz * uv1_scale + uv1_offset;
	//uv1_triplanar_pos = (vec4(VERTEX, 1.0)).xyz * uv1_scale + uv1_offset;
	uv1_power_normal /= dot(uv1_power_normal, vec3(1.0));
	uv1_triplanar_pos *= vec3(1.0, -1.0, 1.0);
	uv1_triplanar_normal_map_pos *= vec3(1.0, -1.0, 1.0);
}

vec4 triplanar_texture(sampler2D p_sampler, vec3 p_weights, vec3 p_triplanar_pos) {
	vec4 samp = vec4(0.0);
	samp += texture(p_sampler, p_triplanar_pos.xy) * p_weights.z;
	samp += texture(p_sampler, p_triplanar_pos.xz) * p_weights.y;
	samp += texture(p_sampler, p_triplanar_pos.zy * vec2(-1.0, 1.0)) * p_weights.x;
	return samp;
}
vec4 triplanar_texture_normal_map(sampler2D p_sampler, vec3 p_weights, vec3 p_triplanar_pos) {
	vec4 samp = vec4(0.0);
	samp += texture(p_sampler, p_triplanar_pos.xy) * p_weights.z;
	samp += texture(p_sampler, p_triplanar_pos.xz) * p_weights.y;
	samp += texture(p_sampler, p_triplanar_pos.zy * vec2(-1.0, 1.0)) * p_weights.x;
	return samp;
}

float remap(float value, float oldMin, float oldMax, float newMin, float newMax) {
	// Normalize the value within the old range (0-1)
	float normalizedValue = (value - oldMin) / (oldMax - oldMin);
	// Scale the normalized value to the new range
	return newMin + normalizedValue * (newMax - newMin);
}

vec2 rotate2D(vec2 v, float angle) {
	float cos_a = cos(angle);
	float sin_a = sin(angle);
	return vec2(v.x * cos_a - v.y * sin_a, v.x * sin_a + v.y * cos_a);
}

mat3 rotation3dZ(float angle) {
  float s = sin(angle);
  float c = cos(angle);

  return mat3(
	vec3(c, s, 0.0),
	vec3(-s, c, 0.0),
	vec3(0.0, 0.0, 1.0)
	);
}

// Function to create a rotation matrix around an arbitrary axis
vec3 rotateZ(vec3 v, float angle) {
  return rotation3dZ(angle) * v;
}

vec3 vector(vec3 norm) {
	return (pow(norm, vec3(5.0 / 11.0)) * 2.0) - 1.0;
}
vec3 norm(vec3 vec) {
	return (vec + 1.0) / 2.0;
}

float get_pitch(mat4 mat) {
	// These elements correspond to the sin(pitch) and cos(pitch) * cos(yaw) terms
	// in the YXZ rotation matrix.
	float m21 = mat[1][2]; // Corresponds to sin(x)
	float m22 = mat[2][2]; // Corresponds to cos(x) * cos(y)

	// We use atan2(sin(x), cos(x)) to get the angle.
	// The cos(y) term cancels out in the division.
	return atan(-m21, m22);
}

void fragment() {
	//UV *= uv1_scale;
	vec3 shade_diffuse = triplanar_texture(swatch_shade, uv1_power_normal, uv1_triplanar_pos).rgb;
	vec3 normal_rn = triplanar_texture_normal_map(swatch_normal, uv1_power_normal, uv1_triplanar_normal_map_pos).rgb;
	vec3 normal_rn_2 = normal_rn;
	//vec3 normal_rn = texture(swatch_normal, UV).rgb;
	//float rot = remap(curr_mat_x, 0.0, 1.0, 0.0, PI);
	float rot = atan(MODEL_MATRIX[0].z, MODEL_MATRIX[0].x);
	vec3 normal_xy_vec = rotateZ(vector(normal_rn), rot);
	vec3 rotted_normal = norm(normal_xy_vec);
	//NORMAL_MAP_DEPTH = normal_rn.z / 1.2;
	NORMAL_MAP = rotted_normal;
	//NORMAL_MAP = norm(vector(normal_rn));
	EMISSION = shade_diffuse;
	//EMISSION = vec3(1.0);
	//EMISSION = vec3();
	//ALBEDO = normal_rn;
	//ALBEDO = rotted_normal;
	//ALBEDO = vec3(pow(0.5, 2.2), pow(0.5, 2.2), pow(1.0, 2.2));
}

void light() {
	// Apply diffuse result to different styles.
	float NdotL = dot(NORMAL, LIGHT);
	vec3 shade_diffuse = triplanar_texture(swatch_shade, uv1_power_normal, uv1_triplanar_pos).rgb;
	//vec3 shade_diffuse = texture(swatch_shade, UV).rgb;
	vec3 diffuse = triplanar_texture(swatch_base, uv1_power_normal, uv1_triplanar_pos).rgb;
	//vec3 diffuse = texture(swatch_base, UV).rgb;
	vec3 proc_diffuse = (LIGHT_COLOR * (1.0 / 3.0)) * diffuse;
	//vec3 proc_diffuse = (LIGHT_COLOR * 1.0) * diffuse;
	//vec3 proc_diffuse = diffuse;
	float light_value = clamp(((NdotL + wrap)), 0.0, 1.0);
	vec3 add_light = vec3(1);
	if (use_shadows) { light_value += (ATTENUATION); }
	if ( light_value > LIGHT_SENSITIVITY ) {
		//DIFFUSE_LIGHT = (diffuse - shade_diffuse);
		DIFFUSE_LIGHT = ((proc_diffuse * add_light) - shade_diffuse);
		//DIFFUSE_LIGHT = (vec3(NdotL))-shade_diffuse;
	} else {
		DIFFUSE_LIGHT *= add_light;
	}
}
