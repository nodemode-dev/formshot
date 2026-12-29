# Fair weather clouds, 1000 m across: puffy white heaps with flat grey bases drifting across a clear blue summer sky
cover = 0.45       # how much of the sky is clouded
big  = fbm(freq=3, octaves=3, gain=0.45, seed=11)
w1   = warp(worley(scale=9, seed=12).f1, amount=0.03, freq=8, octaves=4, seed=13)
w2   = warp(worley(scale=21, seed=14).f1, amount=0.015, freq=14, octaves=4, seed=15)
w3   = worley(scale=48, bend=0.3, seed=16).f1
puff = 0.5 * (1 - w1) + 0.3 * (1 - w2) + 0.18 * (1 - w3)
den  = 1.25 * big + 0.55 * puff - 1.08 + 0.4 * cover
edge = fbm(freq=30, octaves=6, gain=0.6, seed=17)
cl   = (den + 0.09 * (edge - 0.5)).smoothstep(0, 0.09)
body = den.smoothstep(0, 0.35)
lit  = ((den + 0.12 * puff) - (den + 0.12 * puff).offset(shift=(0.012, 0.02))).levels(-0.09, 0.07)
wisp = warp(aniso_noise(scale=(5, 14), octaves=6, gain=0.6, seed=18), amount=0.08, freq=3, octaves=3, seed=19).smoothstep(0.55, 0.9) * 0.3
sky  = ramp(big, [(0.3, "#3f78b8"), (0.6, "#5a93cc"), (0.8, "#7fb0da")])
sha  = mix("#8d99a8", "#f0efec", (0.25 + 0.65 * lit + 0.25 * puff - 0.22 * body).clamp())
material(relief=0.05, tile_size=1000, base=surface(albedo=mix(mix(sky, "#dfe9f0", wisp), sha, cl), roughness=0.92, height=cl * (0.12 + 0.5 * body + 0.5 * puff)))
