# Lapis lazuli, 30 cm across: ultramarine in clots, white calcite haze, flecks and threads of gold pyrite
gold = 0.45        # pyrite flecks
clot = fbm(freq=7, octaves=9, gain=0.7, seed=1)
haze = warp(fbm(freq=5, octaves=8, gain=0.62, mode="ridged", seed=2), amount=0.05, freq=6, octaves=4, seed=3)
d    = fine_detail(size=0.02, specks=0.5, pits=0.08, seed=4)
blue = ramp(clot, [(0.25, "#0c1547"), (0.45, "#1a2f86"), (0.62, "#2b4db5"), (0.8, "#5f83d3")]) * (0.55 + 0.9 * d.tone)
rock = mix(blue, "#c9d2e2", haze.smoothstep(0.7, 1) * clot.smoothstep(0.45, 0.6) * 0.7)
fleck = scatter(density=clot.smoothstep(0.4, 0.7), count=1600, size=0.008, scale=(0.15, 1), rough=0.9, value=(0.6, 1), profile="flat", seed=5)
thread = haze.smoothstep(0.86, 0.95) * fbm(freq=40, octaves=4, gain=0.8, seed=6).smoothstep(0.5, 0.6)
py   = max(fleck, thread).threshold(0.5 - 0.4 * gold)
material(relief=0.0006, tile_size=0.3, base=surface(albedo=mix(rock, "#d6b56a", py), metallic=py, roughness=mix(0.14 + 0.1 * d.tone, 0.3, py), height=0.5 + 0.12 * d.height + 0.08 * py))
