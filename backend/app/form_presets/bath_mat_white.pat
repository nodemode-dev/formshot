# Bath mat, 40 cm across: fat white cotton loops, thick and soft
tracks = 0.4       # pile pushed over by feet
w    = worley(scale=34, bend=0.6, seed=29)
tuft = (1 - w.f1).clamp()
r    = tile_random(w.id, seed=30).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=31)
lie  = warp(fbm(freq=4, octaves=4, gain=0.5, seed=32), amount=0.08, freq=4, octaves=3, seed=33)
side = lie.smoothstep(0.42, 0.58)
yarn = mix("#c5c1b8", "#efece4", (0.3 * r + 0.35 * fuzz + 0.35 * tuft + tracks * 0.5 * (side - 0.5)).clamp())
material(relief=0.028, tile_size=0.4, base=surface(albedo=yarn * (0.6 + 0.45 * tuft), roughness=0.95, height=0.65 * tuft + 0.15 * r + 0.12 * fuzz + 0.12 * side * tracks))
