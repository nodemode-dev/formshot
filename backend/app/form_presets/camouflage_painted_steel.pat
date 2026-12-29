# Camouflage-painted steel, 2 m across: brushed sand, green and brown shapes on armour plate, hard overlaps, rivets, chips and dust
chips = 0.35       # chipped paint
a    = warp(fbm(freq=3, octaves=2, gain=0.3, seed=866), amount=0.06, freq=4, octaves=2, seed=873)
b    = warp(fbm(freq=3, octaves=2, gain=0.3, seed=880), amount=0.06, freq=4, octaves=2, seed=887)
grn  = (a - 0.53).smoothstep(0, 0.004)
brn  = (b - 0.56).smoothstep(0, 0.004)
t    = tiles(count=(2, 2), gap=0.0025, bevel=0.002, height_var=0.3, align="edge", seed=894)
v    = points([(0.05, 0.05), (0.28, 0.05), (0.5, 0.05), (0.72, 0.05), (0.95, 0.05), (0.05, 0.95), (0.28, 0.95), (0.5, 0.95), (0.72, 0.95), (0.95, 0.95), (0.05, 0.28), (0.05, 0.5), (0.05, 0.72), (0.95, 0.28), (0.95, 0.5), (0.95, 0.72)], repeat=(2, 2), size=0.0075, profile="dome", seed=901).height
h    = offset(0.4 * t.height + 0.4 * v, shift=(0.25, 0.25))
soft = fbm(freq=5, octaves=8, gain=0.68, seed=908)
k    = peel_off(height=h, amount=0.03 + 0.22 * chips, size=0.014, rough=0.8, seed=915)
brush = fbm(freq=50, octaves=4, gain=0.8, seed=922)
d    = fine_detail(size=0.02, specks=0.35, pits=0.2, seed=929)
sand = mix("#b59f70", "#cbb88a", 0.5 * d.tone + 0.5 * brush)
col  = mix(mix(sand, mix("#4d5a38", "#667349", 0.5 * d.tone + 0.5 * brush), grn), mix("#5a4030", "#735542", 0.5 * d.tone + 0.5 * brush), brn)
low  = 1 - cavity(h, radius=0.008, strength=12)
dusty = (0.6 * low + soft - 0.55).smoothstep(0, 0.4)
steel = k.gone.threshold(0.5)
material(relief=0.012, tile_size=2, base=surface(albedo=mix(mix(col, "#a3967c", dusty * 0.5), mix("#8a8c8d", "#b3b5b6", d.tone), steel), metallic=steel, roughness=mix(0.76 + 0.12 * d.tone, 0.42 + 0.14 * d.tone, steel), height=h + 0.02 * grn + 0.03 * brn - 0.02 * steel + 0.02 * d.height))
