# Cut pile carpet, 40 cm across: dense burgundy tufts with footprints brushed in
tracks = 0.4       # pile pushed over by feet
w    = worley(scale=88, bend=0.4, seed=1)
tuft = (1 - w.f1).clamp()
r    = tile_random(w.id, seed=2).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=3)
lie  = warp(fbm(freq=4, octaves=4, gain=0.5, seed=4), amount=0.08, freq=4, octaves=3, seed=5)
side = lie.smoothstep(0.42, 0.58)
yarn = mix("#4a1620", "#8f3a46", (0.3 * r + 0.35 * fuzz + 0.35 * tuft + tracks * 0.5 * (side - 0.5)).clamp())
material(relief=0.02, tile_size=0.4, base=surface(albedo=yarn * (0.6 + 0.45 * tuft), roughness=0.95, height=0.65 * tuft + 0.15 * r + 0.12 * fuzz + 0.12 * side * tracks))
