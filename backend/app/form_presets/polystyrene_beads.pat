# Expanded polystyrene, 15 cm across: pressed white beads with flattened faces, hairline gaps, a torn dent
dented = 0.3       # dents
w    = worley(scale=34, bend=0.15, seed=1)
r    = tile_random(w.id, seed=2).value
bead = w.border.smoothstep(0, 0.3)
gap  = (0.05 - w.border).smoothstep(0, 0.05)
cell = worley(scale=200, seed=3).f1
hit  = scatter(count=int(12 * dented + 1), size=0.05, scale=(0.3, 1), softness=1, rough=0.7, seed=4)
col  = mix("#d5d8da", "#f3f5f5", 0.6 * bead + 0.25 * cell + 0.15 * r) * (1 - 0.18 * gap)
material(relief=0.006, tile_size=0.15, base=surface(albedo=col, roughness=0.6 + 0.12 * cell, height=0.5 + 0.35 * bead + 0.12 * r - 0.8 * hit.height * dented * 2))
