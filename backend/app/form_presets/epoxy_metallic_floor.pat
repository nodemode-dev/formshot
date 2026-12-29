# Metallic epoxy floor, 2 m across: pearl pigment poured and moved with a roller, silver rivers and craters in deep blue-grey, glass gloss
pearl = 0.6        # brightness of the pearl
flow = vec2(fbm(freq=2, octaves=4, gain=0.5, seed=410) - 0.5, fbm(freq=2, octaves=4, gain=0.5, seed=417) - 0.5)
a    = warp(fbm(freq=3, octaves=5, gain=0.55, mode="ridged", seed=424), by=flow, amount=0.45).auto_levels()
b    = warp(fbm(freq=5, octaves=6, gain=0.6, seed=431), by=flow, amount=0.35).auto_levels()
cr   = scatter(count=70, size=0.05, scale=(0.15, 1), profile="dome", softness=1, rough=0.3, seed=438)
rim  = (0.18 - abs(cr.height - 0.25)).smoothstep(0, 0.18)
v    = (0.55 * a + 0.45 * b - 0.5 * cr.height + 0.35 * rim).clamp()
fl   = tile_random(worley(scale=240, seed=445).id, seed=452).value
wave = fbm(freq=6, octaves=2, gain=0.4, seed=459)
col  = ramp(v, [(0, "#1f2f44"), (0.3, "#33506e"), (0.55, "#7c94a8"), (0.75, "#c6d0d4"), (1, "#eceae2")])
material(relief=0.001, tile_size=2, base=surface(albedo=mix(col, "#dfe6e8", (fl - 0.7).clamp() * pearl * v), metallic=0, roughness=0.05 + 0.05 * fl + 0.04 * (1 - v), height=0.5 + 0.3 * wave + 0.03 * rim))
