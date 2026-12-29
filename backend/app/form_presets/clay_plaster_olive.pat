# Clay plaster, 1.2 m across: combed with a toothed trowel in rows of half-round fans
age   = 0.35       # stains and wear
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=1)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=2)
@pixel(units=1)
def fans(x, y):
    v = y * 5
    d, far = 9, 0
    for k in range(3):
        j = floor(v) - 1 + k
        u = x * 5 + 0.5 * (j % 2)
        a, b = u - floor(u) - 0.5, v - j
        r = sqrt(a * a + b * b)
        if r < 0.66 and b >= 0:
            d = r
    if d > 5:
        return 0.5
    return 0.5 + 0.5 * cos(6.2832 * 13 * d)
comb = fans()
fine = fbm(freq=110, octaves=5, gain=0.92, seed=3)
arc  = scratches(count=300, bundle_size=4, bundle_width=0.03, length=(0.08, 0.3), width=0.004, angle_spread=180, curve=0.8, profile="round", seed=4)
crk  = fractures(mode="network", scale=5, width=0.0012, wiggle=0.6, branches=0.6, seed=5).depth
coat = ramp((0.5 * soft + 0.5 * d.tone).clamp(), [(0.0, "#6d6a47"), (0.33, "#7d7a55"), (0.67, "#8d8a63"), (1.0, "#9d9a73")]) * (0.75 + 0.5 * d.tone)
coat = mix(coat, "#6b6052", crk.smoothstep(0.3, 0.7) * age)
coat = mix(coat, "#5f564a", soft.smoothstep(0.55, 0.85) * age * 0.6)
material(relief=0.004, tile_size=1.2, base=surface(albedo=coat, roughness=0.82 + 0.08 * d.tone, height=0.3 * soft + 0.45 * comb + 0.1 * arc + 0.12 * fine - 0.2 * crk))
