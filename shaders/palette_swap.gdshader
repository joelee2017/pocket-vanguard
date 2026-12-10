shader_type canvas_item;
// 全域 4 色階色盤替換（螢幕後處理）
// 美術一律使用灰階：1.0 = Shade 0（最亮）、0.66 = Shade 1、0.33 = Shade 2、0.0 = Shade 3（最深）

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform vec4 shade0 : source_color = vec4(0.608, 0.737, 0.059, 1.0); // #9BBC0F
uniform vec4 shade1 : source_color = vec4(0.545, 0.675, 0.059, 1.0); // #8BAC0F
uniform vec4 shade2 : source_color = vec4(0.188, 0.384, 0.188, 1.0); // #306230
uniform vec4 shade3 : source_color = vec4(0.059, 0.220, 0.059, 1.0); // #0F380F
uniform bool invert = false;

void fragment() {
	vec3 src = texture(screen_texture, SCREEN_UV).rgb;
	float lum = dot(src, vec3(0.299, 0.587, 0.114));
	// 3 = 最亮 ... 0 = 最深
	int level = int(clamp(floor(lum * 3.0 + 0.5), 0.0, 3.0));
	if (invert) {
		level = 3 - level;
	}
	vec4 c = shade3;
	if (level == 3) {
		c = shade0;
	} else if (level == 2) {
		c = shade1;
	} else if (level == 1) {
		c = shade2;
	}
	COLOR = vec4(c.rgb, 1.0);
}
