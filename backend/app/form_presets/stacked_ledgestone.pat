# Ledgestone cladding, 1.2 m across: long thin splits of quartzite stacked dry, some proud, deep black shadow between
t    = ashlar(count=(4, 18), course_var=0.6, length_var=0.7, gap=0.0025, bevel=0.003, height_var=0.9, wear=0.7, seed=1)
q    = tile_random(t.id, seed=3).value
rough_ = 0.6       # how rough the split faces are
face = t.height.smoothstep(0.02, 0.1)
split = warp(aniso_noise(scale=(18, 60), octaves=5, gain=0.65, seed=4), amount=0.02, freq=8, octaves=3, seed=5)
d    = fine_detail(id=t.id, size=0.03, specks=0.45, pits=0.25, seed=6)
stone = palette(id=t.id, colors=[(0, "#8d8577"), (0.3, "#b0a48e"), (0.5, "#6f6a63"), (0.7, "#a4815a"), (0.85, "#c9bfaa"), (1, "#7d6a58")], size=0.1, seed=7) * (0.45 + 0.25 * split + 0.85 * d.tone)
material(relief=0.045, tile_size=1.2, base=surface(albedo=mix("#2b2722", stone, face), roughness=0.84, height=face * (0.2 + 0.55 * q + 0.22 * rough_ * split) + 0.05 * d.height))
