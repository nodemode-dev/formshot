# Chip seal road, 90 cm across: country lane dressed with loose pale chippings rolled into tar, bare black streaks where wheels have picked them out
lost = 0.4         # chips torn out
pale = 0.5         # colour of the chips
trk  = aniso_noise(scale=(7, 1), octaves=3, gain=0.6, seed=1941)
f    = fbm(freq=9, octaves=7, gain=0.68, seed=1942)
keep1 = (1.35 - lost - 0.75 * trk.smoothstep(0.35, 0.8) - 0.55 * (f - 0.5)).smoothstep(0.1, 0.6)
p    = aggregate(gone=(1 - keep1) * 0.5, size=0.022, smallest=0.008, amount=1, large=0.8, proud=1, angular=1, rough=0.4, depth=0.2, seed=1943)
own  = tile_random(p.id, seed=1944).value
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=1945)
on   = p.stone * keep1.smoothstep(0.2, 0.4)
tar  = mix("#262524", "#403d39", f) * (0.6 + 0.8 * d.tone)
chip = mix(ramp(own, ["#5f6468", "#7d8284", "#9da0a0", "#8a7f78"]), ramp(own, ["#a3907a", "#c5b69c", "#dacfb9", "#b08c74"]), pale) * (0.55 + 0.3 * p.height + 0.5 * d.tone)
wall = mix(tar, chip, on)
material(relief=0.02, tile_size=0.9, base=surface(albedo=wall, roughness=mix(0.38 + 0.2 * f, 0.9, on), height=0.75 * p.height + 0.25 * on + 0.12 * f + 0.04 * d.height))
