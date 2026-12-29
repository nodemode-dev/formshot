# Chernozem, black earth, 30 cm across: crumbly prairie topsoil in rounded peds with deep pores, white root hairs and threads of lime
roots = 0.5        # root hairs and lime threads
peds = worley(scale=4, bend=0.7, seed=11)
c    = rocks(size=0.05, smallest=0.006, large=0.35, amount=1, patchy=0.5, chunky=0.8, rough=1, rounding=0.75, seed=12)
r    = tile_random(c.id, seed=13).value
d    = fine_detail(id=c.id, size=0.02, specks=0.3, pits=0.8, bumps=0.4, seed=14)
pore = (0.16 - peds.border).smoothstep(0, 0.16)
th   = scratches(count=int(20 + 160 * roots), length=(0.06, 0.24), width=0.0032, width_var=0.5, angle_spread=180, curve=0.9, profile="round", rough=0.7, seed=15).smoothstep(0.15, 0.5)
soil = palette(id=c.id, colors=[(0, "#3a302a"), (0.45, "#4a3e35"), (0.8, "#5a4a3e"), (1, "#332c28")], size=0.06, seed=16) * (0.6 + 0.9 * d.tone) * (0.9 + 0.3 * r)
h    = 0.3 * c.height + 0.8 * peds.border.smoothstep(0, 0.4).pow(0.7) + 0.04 * d.height
material(relief=0.09, tile_size=0.3, base=surface(albedo=mix(soil * (1 - 0.25 * pore), "#bcae98", th * 0.85), roughness=0.95 - 0.1 * r, height=h + 0.07 * th))
