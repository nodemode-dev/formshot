# Honeycomb weathering, 1.2 m across: salt wind has eaten golden sandstone into a honeycomb of round deep cells with thin walls left standing

eaten = 0.6        # how far the cells have opened
a = worley(scale=9, jitter=0.85, bend=0.3, seed=1281)
b = worley(scale=22, jitter=0.9, bend=0.3, seed=1282)
where = fbm(freq=2, octaves=4, gain=0.5, seed=1283)
oa = tile_random(a.id, seed=1284).value
thick = 0.2 - 0.17 * eaten + 0.3 * (0.52 - where).clamp()
ca = (a.border - thick).smoothstep(0, 0.2) * (oa > 0.12)
cb = (b.border - thick).smoothstep(0, 0.22) * (1 - (a.border - thick).smoothstep(-0.05, 0.02))
beds = warp(aniso_noise(scale=(2, 40), octaves=4, gain=0.65, seed=1285), amount=0.02, freq=3, octaves=3, seed=1286)
sand = fbm(freq=110, octaves=4, gain=0.9, seed=1287)
d = fine_detail(size=0.02, specks=0.6, pits=0.4, seed=1288)
hue = ramp(0.7 * beds + 0.3 * where, [(0.2, "#a06f3f"), (0.45, "#c39459"), (0.65, "#d9b27a"), (0.85, "#b57c4a")])
stone = hue * (1 - 0.45 * ca - 0.2 * cb) * (0.45 + 0.65 * d.tone + 0.4 * sand)
material(relief=0.14, tile_size=1.2, base=surface(albedo=stone, roughness=0.92 + 0.06 * d.tone, height=0.85 - 0.72 * ca * (0.6 + 0.4 * oa) - 0.2 * cb + 0.05 * beds + 0.02 * sand + 0.03 * d.height))
