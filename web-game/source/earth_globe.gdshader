shader_type canvas_item;
render_mode unshaded;

uniform float turn = 0.0;

float cell_noise(vec2 p) {
	vec2 base = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	float a = fract(sin(dot(base, vec2(127.1, 311.7))) * 43758.5);
	float b = fract(sin(dot(base + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5);
	float c = fract(sin(dot(base + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5);
	float d = fract(sin(dot(base + 1.0, vec2(127.1, 311.7))) * 43758.5);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float continent(vec2 coord, vec2 center, vec2 radius) {
	vec2 delta = abs(coord - center);
	delta.x = min(delta.x, 1.0 - delta.x);
	return 1.0 - length(delta / radius);
}

void fragment() {
	vec2 disk = (UV - .5) * 2.0;
	float radius = length(disk);
	vec3 normal = vec3(disk.x, -disk.y, sqrt(max(0.0, 1.0 - dot(disk, disk))));
	vec2 map = vec2(fract(atan(normal.x, normal.z) / TAU + .55 + turn),
		asin(clamp(normal.y, -1.0, 1.0)) / PI + .5);
	vec2 warped = map + vec2(cell_noise(map * 23.0), cell_noise(map * 24.0 + 17.0)) * .047 - .023;
	float land = continent(warped, vec2(.22, .67), vec2(.119, .19));
	land = max(land, continent(warped, vec2(.35, .39), vec2(.068, .21)));
	land = max(land, continent(warped, vec2(.52, .50), vec2(.085, .17)));
	land = max(land, continent(warped, vec2(.66, .70), vec2(.192, .145)));
	land = max(land, continent(warped, vec2(.72, .64), vec2(.11, .095)));
	land = max(land, continent(warped, vec2(.84, .35), vec2(.067, .07)));
	float edges = cell_noise(map * 78.0) * .15 - .08;
	float detail = cell_noise(map * 34.0) * .57 + cell_noise(map * 89.0) * .43;
	vec3 sea = mix(vec3(.027, .12, .27), vec3(.10, .39, .67), detail);
	vec3 ground = mix(vec3(.15, .32, .23), vec3(.64, .60, .37), detail);
	vec3 surface = mix(sea, ground, smoothstep(-.032, .015, land + edges));
	float vapor = cell_noise(map * vec2(34.0, 72.0) + vec2(turn * 8.0, 3.0))
		* .66 + cell_noise(map * vec2(87.0, 129.0)) * .34;
	float clouds = smoothstep(.58, .86, vapor) * .85;
	float frost = smoothstep(.875, .975, abs(normal.y) + detail * .065);
	surface = mix(surface, vec3(.83, .92, 1.0), max(clouds, frost));
	float light = smoothstep(-.46, .84, dot(normal, normalize(vec3(-.65, .46, .82))));
	surface *= mix(.25, 1.1, light);
	surface += vec3(.22, .55, .93) * pow(1.0 - normal.z, 3.0) * .66;
	float edge = 1.0 - smoothstep(.992, 1.0, radius);
	float halo = (1.0 - smoothstep(.995, 1.0, radius)) * .20;
	COLOR = vec4(surface + vec3(.16, .38, .6) * halo, edge);
}
