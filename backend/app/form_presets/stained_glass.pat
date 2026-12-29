# Stained glass, 60 cm across: hand-blown pieces with seeds and streaks between lead, black joints with solder at the crossings
bright = 0.5       # how much light comes through
w    = worley(scale=6, jitter=0.95, bend=0.15, seed=1)
r, q = tile_random(w.id, seed=2).value, tile_random(w.id, seed=3).value
lead = (0.085 - w.border).smoothstep(0, 0.02)
came = (0.085 - w.border).smoothstep(0, 0.085).pow(0.6)
swirl = warp(fbm(freq=7, octaves=5, gain=0.55, seed=4), amount=0.06, freq=6, octaves=3, seed=5)
seed_ = scatter(count=1100, size=0.003, scale=(0.2, 1), softness=1, seed=6)
hue  = ramp(r, [(0, "#1f56b0"), (0.17, "#c0282c"), (0.33, "#e8a723"), (0.5, "#2f8f57"), (0.66, "#6b3fa0"), (0.82, "#e9e2c8"), (0.92, "#2fa3b8")], interpolation="constant")
glass = mix(hue * 0.7, hue * 1.15, swirl.smoothstep(0.3, 0.7))
fine = fbm(freq=80, octaves=4, gain=0.8, seed=7)
pb   = mix("#3a3b3d", "#66686a", fine)
material(relief=0.016, tile_size=0.6, base=surface(albedo=mix(glass, pb, lead), roughness=mix(0.05 + 0.08 * swirl, 0.55 + 0.1 * fine, lead), height=mix(0.25 + 0.14 * swirl + 0.08 * q + 0.05 * seed_, 0.6 + 0.35 * came + 0.04 * fine, lead), emissive=glass * (1 - lead) * bright * 0.7))
