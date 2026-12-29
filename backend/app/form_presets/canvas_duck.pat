# Heavy duck canvas, 12 cm across: two-ply yarns packed close, unbleached, seed specks and a faint crease
specks = 0.5       # brown seed specks
w    = weave(count=110, rows=100, width=1.15, across_width=1.05, rough=0.5, fibres=12, plies=2, twist=0.6, hairs=0.2, seed=1)
r    = tile_random(w.id, seed=2).value
soft = fbm(freq=3, octaves=6, gain=0.6, seed=3)
seed_ = scatter(count=int(140 * specks), shape="line", size=0.008, scale=(0.3, 1), aspect=0.12, seed=4)
yarn = mix("#a3967c", "#ebe1c9", w.tone) * (0.86 + 0.16 * r + 0.12 * soft)
material(relief=0.006, tile_size=0.12, base=surface(albedo=mix(yarn * (0.55 + 0.45 * w.height), "#6d5236", seed_ * 0.7), roughness=0.86, height=0.9 * w.height + 0.1 * soft))
