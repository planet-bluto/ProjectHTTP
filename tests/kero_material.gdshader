shader_type spatial;

render_mode blend_mix, diffuse_toon, ambient_light_disabled;

uniform float LIGHT_SENSITIVITY: hint_range(-1.0, 1.0) = 0.0;
uniform float wrap: hint_range(0, 1.0) = 0.0;
uniform bool use_shadows = true;
uniform sampler2D template_texture : source_color,filter_nearest;

uniform bool use_override = false;
uniform sampler2D override_texture : source_color,filter_nearest;

const int template_base_1 = 0xFF0000;
const int template_shade_1 = 0x400000;
const int template_base_2 = 0x00FF00;
const int template_shade_2 = 0x004000;
const int template_base_3 = 0x0000FF;
const int template_shade_3 = 0x000040;
const int template_base_4 = 0x00FFFF;
const int template_shade_4 = 0x004040;

uniform vec4 swatch_base_1: source_color = vec4(1, 0, 0, 1);
uniform vec4 swatch_shade_1: source_color = vec4(0.5, 0, 0, 1);
uniform vec4 swatch_base_2: source_color = vec4(0, 1, 0, 1);
uniform vec4 swatch_shade_2: source_color = vec4(0, 0.5, 0, 1);
uniform vec4 swatch_base_3: source_color = vec4(0, 0, 1, 1);
uniform vec4 swatch_shade_3: source_color = vec4(0, 0, 0.5, 1);
uniform vec4 swatch_base_4: source_color = vec4(0, 1, 1, 1);
uniform vec4 swatch_shade_4: source_color = vec4(0, 0.5, 0.5, 1);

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

vec3 apply_base(vec2 ThisUV) {
	if (use_override) {
		return texture(override_texture, ThisUV).rgb;
	} else {
		vec3 xyz = texture(template_texture, ThisUV).rgb;
		vec3 result = xyz;
		
		int base_template[4] = int[]( template_base_1, template_base_2, template_base_3, template_base_4 );
		vec4 base_swatches[4] = vec4[]( swatch_base_1, swatch_base_2, swatch_base_3, swatch_base_4 );
		
		for (int i = 0; i < 4; i++) {
			int this_temp = base_template[i];
			vec4 this_swatch = base_swatches[i];
			
			if (color_enough(xyz, hexToVec(this_temp))) { result = this_swatch.rgb; }
			if (result != xyz) { break; }
		}
		
		return result;
	}
}

vec3 apply_shade(vec2 ThisUV) {
	if (use_override) {
		return texture(override_texture, ThisUV+vec2(0.5,0)	).rgb;
	} else {
		vec3 xyz = texture(template_texture, ThisUV).rgb;
		vec3 shadeQuery = texture(template_texture, ThisUV+vec2(0.5,0)).rgb;
		vec3 result = xyz;
		
		int base_template[4] = int[]( template_base_1, template_base_2, template_base_3, template_base_4 );
		vec4 base_swatches[4] = vec4[]( swatch_base_1, swatch_base_2, swatch_base_3, swatch_base_4 );
		vec4 shade_swatches[4] = vec4[]( swatch_shade_1, swatch_shade_2, swatch_shade_3, swatch_shade_4 );
		
		for (int i = 0; i < 4; i++) {
			int this_temp = base_template[i];
			vec4 this_swatch = shade_swatches[i];
			vec4 base_swatch = base_swatches[i];
			
	//		if (color_enough(shadeQuery, hexToVec(this_temp))) { result = base_swatch.rgb; }
			if (color_enough(xyz, hexToVec(this_temp))) { result = this_swatch.rgb; }
			if (result != xyz) { break; }
		}
		
		return result;
	}
}

void fragment() {
	vec3 shade_diffuse = apply_shade(UV);
	EMISSION = shade_diffuse;
}

void light() {
	// Apply diffuse result to different styles.
	float NdotL = dot(NORMAL, LIGHT);
	vec3 shade_diffuse = apply_shade(UV);
	vec3 diffuse = apply_base(UV);
	float light_value = (NdotL + wrap);
	vec3 add_light = vec3(1);
	if (use_shadows) { light_value += (ATTENUATION - 1.0); }
	if ( light_value > LIGHT_SENSITIVITY ) {
		//DIFFUSE_LIGHT = (diffuse - shade_diffuse);
		DIFFUSE_LIGHT = ((diffuse * add_light) - shade_diffuse);
		//DIFFUSE_LIGHT = (vec3(NdotL))-shade_diffuse;
	} else {
		DIFFUSE_LIGHT *= add_light;
	}
}
