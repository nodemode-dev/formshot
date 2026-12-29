# Power-floated screed, 2 m across: burnished in big overlapping rings of the float
age   = 0.35       # stains and wear
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=14)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=15)
fine = fbm(freq=110, octaves=5, gain=0.92, seed=16)
@pixel(units=4, out="ring")
def floats(x, y):
    v = 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            u, w = (i + 4) % 4, (j + 4) % 4
            r = hypot(x - i - rnd(u, w, 1), y - j - rnd(u, w, 2))
            v = max(v, smoothstep(0.95 - r, 0, 0.1) * (0.5 + 0.5 * sin(70 * r)) * rnd(u, w, 3))
    return v
arc  = floats().ring
coat = ramp((0.5 * soft + 0.5 * d.tone).clamp(), [(0.0, "#7d7c77"), (0.33, "#8a8984"), (0.67, "#97968f"), (1.0, "#a4a39c")]) * (0.75 + 0.5 * d.tone)
coat = mix(coat, coat * 0.8, arc * 0.5)
coat = mix(coat, "#5f564a", soft.smoothstep(0.55, 0.85) * age * 0.6)
material(relief=0.002, tile_size=2, base=surface(albedo=coat, roughness=0.42 + 0.08 * d.tone, height=0.5 * soft + 0.1 * arc + 0.06 * fine))
