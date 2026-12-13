shader_type canvas_item;

// Büyülü mavi engel (MAGIC_BARRIER) için karanlık-fantastik pixel-art çözülme shader'ı.
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec2 rect_size = vec2(48.0, 16.0);
uniform float seed_offset = 0.0;

uniform vec4 core_color : source_color = vec4(0.10, 0.30, 0.72, 0.56);
uniform vec4 mid_color : source_color = vec4(0.24, 0.62, 0.96, 0.82);
uniform vec4 glow_color : source_color = vec4(0.48, 0.92, 1.0, 0.96);
uniform vec4 burn_color : source_color = vec4(0.92, 0.99, 1.0, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.55;
	for (int i = 0; i < 3; i++) {
		v += amp * value_noise(p);
		p = p * 2.05 + vec2(17.1, 31.7);
		amp *= 0.48;
	}
	return v;
}

void fragment() {
	vec2 safe_size = max(rect_size, vec2(4.0, 4.0));
	vec2 px = floor(UV * safe_size);
	vec2 puv = (px + 0.5) / safe_size;

	// Kenara piksel uzaklığı (yatay/dikey fark etmeksizin keskin 1px çerçeve)
	float dist_edge = min(
		min(px.x, safe_size.x - 1.0 - px.x),
		min(px.y, safe_size.y - 1.0 - px.y)
	);
	float border_outer = 1.0 - step(1.0, dist_edge);
	float border_inner = (1.0 - step(2.0, dist_edge)) * step(1.0, dist_edge);

	// Çözülürken duman/kıvılcım hafifçe yukarı süzülür
	vec2 sample_px = px + vec2(0.0, dissolve * 5.0);

	// Akan büyülü enerji dalgaları
	float flow_a = fbm(sample_px * 0.13 + vec2(seed_offset, TIME * 1.15));
	float flow_b = fbm(sample_px * 0.21 + vec2(-TIME * 0.75, seed_offset * 1.7));
	float energy = clamp(flow_a * 0.65 + flow_b * 0.55, 0.0, 1.0);
	float pulse = 0.82 + 0.18 * sin(TIME * 3.8 + seed_offset);

	// İnce çapraz rün/mühür ızgarası
	float d1 = abs(fract((px.x + px.y) / 10.0) - 0.5);
	float d2 = abs(fract((px.x - px.y) / 10.0) - 0.5);
	float lattice = max(1.0 - step(0.075, d1), 1.0 - step(0.075, d2));
	float lattice_glow = lattice * (0.28 + 0.35 * sin(TIME * 2.6 + (px.x + px.y) * 0.22));

	// İçeride yavaşça yükselen büyülü kıvılcım noktaları
	vec2 mote_px = floor(px + vec2(0.0, floor(TIME * 5.0)));
	float mote = step(0.955, hash21(mote_px + vec2(seed_offset, 3.1)));

	// Temel renk + kenar parıltısı
	vec3 col = mix(core_color.rgb, mid_color.rgb, smoothstep(0.28, 0.78, energy));
	col = mix(col, glow_color.rgb, clamp(lattice_glow + mote * 0.65, 0.0, 1.0));
	col = mix(col, glow_color.rgb, border_inner * 0.55 * pulse);
	col = mix(col, burn_color.rgb, border_outer * 0.82 * pulse);

	float alpha = mix(core_color.a, mid_color.a, energy * 0.75);
	alpha = max(alpha, lattice_glow * 0.72);
	alpha = max(alpha, mote * 0.85);
	alpha = max(alpha, border_inner * 0.78 * pulse);
	alpha = max(alpha, border_outer * 0.96 * pulse);

	// Savaşçı kılıcıyla vurunca mavi-beyaz sekme parlaması
	if (hit_flash > 0.001) {
		float ripple = 0.6 + 0.4 * sin(dist_edge * 1.4 - TIME * 24.0);
		col = mix(col, burn_color.rgb, hit_flash * (0.55 + 0.35 * ripple));
		alpha = clamp(alpha + hit_flash * 0.32, 0.0, 1.0);
	}

	// Yavaş yavaş piksel piksel çözülme maskesi (gürültü + merkezden/aşağıdan yukarı erime)
	if (dissolve > 0.001) {
		float n_dissolve = fbm(sample_px * 0.23 + vec2(seed_offset * 2.3, -dissolve * 0.8));
		float center_bias = 1.0 - clamp(dist_edge / 7.0, 0.0, 1.0);
		float mask = clamp(n_dissolve * 0.74 + (1.0 - puv.y) * 0.16 + center_bias * 0.10, 0.0, 0.999);
		float threshold = dissolve * 1.16 - 0.04;

		if (mask < threshold) {
			discard;
		}

		// Çözülen sınır boyunca parlak camgöbeği -> beyaz yanma kenarı
		float edge_dist = mask - threshold;
		float edge_width = 0.16;
		float burn_band = (1.0 - smoothstep(0.0, edge_width, edge_dist)) * smoothstep(0.0, 0.08, dissolve);
		float hot_rim = (1.0 - smoothstep(0.0, edge_width * 0.42, edge_dist)) * smoothstep(0.0, 0.08, dissolve);

		col = mix(col, glow_color.rgb * 1.25, burn_band);
		col = mix(col, burn_color.rgb * 1.35, hot_rim);
		alpha = max(alpha, burn_band * 0.98);
		// Son %15'te kalan son kıvılcımlar yumuşakça sönsün
		alpha *= 1.0 - smoothstep(0.84, 1.0, dissolve);
	}

	COLOR = vec4(col, clamp(alpha, 0.0, 1.0));
}
