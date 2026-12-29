# Cushion moss, 40 cm across: soft domes of tiny stars from lime to deep green, brown needles caught on top
damp = 0.5         # 0 = dry and pale, 1 = wet and dark
hump = worley(scale=7, bend=0.6, seed=1)
dome = (1 - hump.f1.pow(1.6)).clamp() * hump.border.smoothstep(0, 0.35)
star = worley(scale=90, bend=0.4, seed=2)
tuft = (1 - star.f1).clamp()
fuzz = fbm(freq=100, octaves=5, gain=0.9, seed=3)
r    = tile_random(star.id, seed=4).value
soft = fbm(freq=5, octaves=6, gain=0.6, seed=5)
tone = 0.4 * tuft + 0.3 * fuzz + 0.25 * dome + 0.2 * (r - 0.5) + 0.15 * soft
green = ramp(tone, [(0.2, "#1e2b10"), (0.42, "#3f5a1d"), (0.62, "#6b8a2e"), (0.85, "#a9bd57")]) * (1.2 - 0.45 * damp)
nd   = scatter(count=90, shape="line", size=0.03, scale=(0.4, 1), aspect=0.03, angle_spread=360, profile="flat", seed=6)
material(relief=0.045, tile_size=0.4, base=surface(albedo=mix(green, "#7a5230", nd.height.smoothstep(0.2, 0.5)), roughness=0.94 - 0.15 * damp * (1 - tuft), height=0.75 * dome + 0.12 * tuft + 0.07 * fuzz + 0.03 * nd.height))
