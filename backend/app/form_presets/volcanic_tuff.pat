# Volcanic tuff, 60 cm across: soft yellow-brown ash stone stuffed with grey lapilli, white pumice crumbs and holes where they fell out

lapilli = 0.6      # how many stones sit in the ash
fallen = 0.35      # share that has fallen out
k = aggregate(size=0.12, smallest=0.035, amount=0.35, large=0.35, proud=0.35, angular=0.6, rough=0.8, seed=381)
own, two = tile_random(k.id, seed=382).value, tile_random(k.id, seed=383).value
some = k.stone * (lapilli + 0.25 - own).smoothstep(0, 0.02)
gone = some * (fallen - two).smoothstep(0, 0.02)
d = fine_detail(size=0.025, specks=0.7, pits=0.3, seed=384)
ash = palette(colors=[(0, "#b0905c"), (0.4, "#c2a471"), (0.7, "#9d7d4e"), (0.9, "#cfb88c")], size=0.18, seed=385)
bit = ramp(two, [(0, "#6d6862"), (0.5, "#8c8378"), (0.66, "#ddd2bd"), (0.86, "#8f4f36"), (0.95, "#46423e")], interpolation="constant")
stone = mix(ash, bit, some * (1 - gone))
stone = mix(stone, "#76592f", 0.6 * gone) * (0.5 + d.tone)
big = fbm(freq=4, octaves=6, gain=0.6, seed=386)
material(relief=0.025, tile_size=0.6, base=surface(albedo=stone, roughness=0.9 + 0.08 * d.tone, height=0.45 + 0.15 * big + 0.12 * d.height + some * (k.height - 0.55) * 0.7 - 0.28 * gone))
