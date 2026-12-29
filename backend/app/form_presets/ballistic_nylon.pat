# Ballistic nylon, 8 cm across: coarse paired filaments in a basket weave, black, scuffed grey on the crowns
scuff = 0.35       # grey scuffs
w    = weave(count=44, rows=40, pattern="basket", over=2, width=1.0, across_width=1.0, rough=0.25, fibres=22, twist=0.05, hairs=0.08, seed=1)
r    = tile_random(w.id, seed=2).value
soft = fbm(freq=5, octaves=7, gain=0.68, seed=3)
rub  = w.height.smoothstep(0.75, 1) * soft.smoothstep(0.52, 0.72) * scuff
cloth = mix("#141416", "#46474b", w.tone) * (0.8 + 0.3 * r)
material(relief=0.012, tile_size=0.08, base=surface(albedo=mix(cloth, "#8d8e90", rub), roughness=0.44 + 0.2 * w.fray + 0.25 * rub, height=w.height))
