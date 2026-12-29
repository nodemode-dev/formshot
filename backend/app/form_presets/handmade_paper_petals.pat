# Handmade paper with petals, 22 cm across: thick cotton rag sheet with pressed petals, bits of leaf and grass caught in the fibres
petals = 0.5       # how many petals
gloss = 0.5        # how glossy it is
fine = fbm(freq=110, octaves=4, gain=0.9, seed=790)
a    = scatter(count=int(26 + 90 * petals), shape="leaf", size=0.036, scale=(0.4, 1), aspect=0.62, value=(0.5, 1), rough=0.6, seed=797)
b    = scatter(count=int(10 + 50 * petals), shape="leaf", size=0.032, scale=(0.4, 1), aspect=0.26, value=(0.5, 1), seed=806)
c    = scratches(count=int(30 + 110 * petals), length=(0.03, 0.11), width=0.0022, angle_spread=180, curve=0.8, seed=814)
fib  = scratches(count=2600, length=(0.012, 0.05), width=0.0016, angle_spread=180, curve=0.9, profile="round", seed=825)
lump = fbm(freq=22, octaves=5, gain=0.72, seed=832)
veil = (0.7 * lump + 0.5 * fib).smoothstep(0.3, 0.8)
hue  = ramp(tile_random(a.id, seed=841).value, [(0, "#c44a68"), (0.3, "#e29a3b"), (0.55, "#8a5a9e"), (0.78, "#d9798a")], interpolation="constant") * (0.75 + 0.35 * abs(a.uv.y).smoothstep(0, 0.6))
oa   = a.height.smoothstep(0.05, 0.2) * (1 - 0.65 * veil)
ob   = b.height.smoothstep(0.05, 0.2) * (1 - 0.6 * veil)
material(relief=0.004, tile_size=0.22, base=surface(albedo=mix(mix(mix(mix("#ddd2bb", "#efe9da", 0.5 * lump + 0.3 * fib + 0.2 * fine), "#97854f", c * 0.7), "#5d7440", ob * 0.85), hue, oa * 0.9),
    roughness=((0.9 - 0.08 * oa) * (1.5 - gloss)).clamp(0.02, 1), height=0.5 * lump + 0.22 * fib + 0.12 * a.height + 0.1 * b.height + 0.12 * c + 0.08 * fine))
