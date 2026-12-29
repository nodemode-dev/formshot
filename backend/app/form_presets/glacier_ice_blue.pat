# Glacier ice, 1 m across: scalloped by meltwater, deep blue hollows, white bubbly bands and grit frozen in
melt = 0.5         # wet gloss
w    = worley(scale=9, bend=0.6, seed=1)
cup  = (w.f1 * w.f1).clamp()
v    = worley(scale=22, bend=0.6, seed=2)
cup2 = (v.f1 * v.f1).clamp()
band = warp(waves(shape="sine", freq=(1, 4)), amount=0.12, freq=3, octaves=5, seed=3)
bub  = fbm(freq=60, octaves=6, gain=0.8, seed=4)
crk  = fractures(mode="network", scale=9, width=0.0016, wiggle=0.3, branches=0.4, seed=5).depth
grit = scatter(density=band.smoothstep(0.5, 0.9), count=500, size=0.005, scale=(0.2, 1), rough=0.9, seed=6)
h    = 0.6 * cup + 0.25 * cup2
milk = (0.45 * band + 0.35 * bub + 0.4 * h).smoothstep(0.35, 0.85)
ice  = mix("#2f7fa8", "#d6eaf0", milk)
ice  = mix(mix(ice, "#8fc6db", crk.smoothstep(0.2, 0.6) * 0.5), "#4a443d", grit * 0.8)
material(relief=0.05, tile_size=1.0, base=surface(albedo=ice, roughness=0.36 - 0.28 * melt + 0.16 * milk, height=h + 0.02 * bub * milk - 0.03 * crk))
