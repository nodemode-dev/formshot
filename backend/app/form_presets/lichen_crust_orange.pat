# Orange lichen, 60 cm across: orange rosettes over grey rock
cover = 0.5        # how far it has spread
k    = colonies(size=0.09, levels=4, amount=0.12 + 0.55 * cover, form="rosette", lobes=0.8, edge=0.8, porosity=0.35, grain=0.008, seed=1)
d    = fine_detail(size=0.02, specks=0.5, pits=0.4, seed=2)
soft = fbm(freq=8, octaves=8, gain=0.65, seed=3)
col  = mix("#807d78" * (0.55 + 0.9 * d.tone), ramp((0.5 * k.interior + 0.5 * k.random), [(0.0, "#c57a22"), (0.33, "#d8923a"), (0.67, "#a96318"), (1.0, "#e6ad5c")]), k.mask)
material(relief=0.012, tile_size=0.6, base=surface(albedo=col, roughness=0.93, height=0.55 * soft + 0.2 * k.height * k.mask + 0.12 * d.height))
