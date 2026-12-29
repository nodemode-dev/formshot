# Slurried brick wall, 1.1 m across: red brick washed over with white mortar and half wiped off again, faces show through in smears
slurry = 0.55      # how much of the brick is covered
b    = bricks(id=None, size=0.07143, joint=0.008, variety=0.6, chips=0.3, pits=0.2, recess=0, hollow=0.35, smear=0.35, aged=0.25, count=(5, 14), bond="common", seed=471)
own  = tile_random(b.piece, seed=472)
clay = ramp(own, [(0, "#8c5443"), (0.333, "#9e6653"), (0.667, "#7e4737"), (1, "#ac7d67")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#d9d2c2" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.6 * b.film), b.brick)
rub  = warp(aniso_noise(scale=(9, 30), octaves=6, gain=0.7, seed=473), amount=0.03, freq=5, octaves=4, seed=474)
puff = fbm(freq=7, octaves=8, gain=0.68, seed=475)
on   = (0.55 * rub + 0.75 * puff + 0.25 * tile_random(b.piece, seed=476).value - 1.12 + 0.75 * slurry).smoothstep(0, 0.2)
coat = mix("#c9c1b0", "#ebe6da", b.tone)
wall = mix(wall, coat, max(on * 0.94, 0.5 * b.film))
material(relief=0.07143, tile_size=1.1, base=surface(albedo=wall, roughness=mix(0.92, 0.85, b.brick), height=b.height + 0.1 * on * (0.6 + rub)))
