# Orange peel, 10 cm across: waxed skin with oil pits of two sizes, small green scar, soft sheen
wax  = 0.6         # wax on the skin
a    = scatter(count=1100, size=0.0125, scale=(0.5, 1), evenness=0.85, softness=1, seed=1)
b    = scatter(count=2400, size=0.0055, scale=(0.5, 1), evenness=0.6, softness=1, seed=2)
pit  = max(a.height, 0.55 * b.height)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=3)
lump = fbm(freq=14, octaves=3, gain=0.45, seed=4)
scar = colonies(size=0.04, amount=0.025, edge=0.7, lobes=0.6, seed=5)
col  = mix("#e8851c", "#f7a63a", 0.5 * soft + 0.35 * lump + 0.15 * (1 - pit)) * (1 - 0.2 * pit)
material(relief=0.01, tile_size=0.1, base=surface(albedo=mix(col, "#a08a4a", scar.mask * 0.7), roughness=0.42 - 0.2 * wax + 0.1 * pit + 0.3 * scar.mask, height=0.6 + 0.25 * lump - 0.4 * pit + 0.06 * scar.mask))
