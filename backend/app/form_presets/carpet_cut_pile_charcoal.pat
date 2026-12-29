# Cut pile carpet, 40 cm across: thick charcoal yarn cut short and dense
tracks = 0.4       # pile pushed over by feet
w    = worley(scale=52, bend=0.3, seed=26)
tuft = (1 - w.f1).clamp()
r    = tile_random(w.id, seed=27).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=28)
lie  = warp(fbm(freq=4, octaves=4, gain=0.5, seed=29), amount=0.08, freq=4, octaves=3, seed=30)
side = lie.smoothstep(0.42, 0.58)
yarn = mix("#2c2c2f", "#5c5c61", (0.3 * r + 0.35 * fuzz + 0.35 * tuft + tracks * 0.5 * (side - 0.5)).clamp())
material(relief=0.02, tile_size=0.4, base=surface(albedo=yarn * (0.6 + 0.45 * tuft), roughness=0.95, height=0.65 * tuft + 0.15 * r + 0.12 * fuzz + 0.12 * side * tracks))
