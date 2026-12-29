# Cork sheet, 40 cm across: pressed granules from honey to dark bark, soft pits between them
dark_share = 0.22  # share of dark bark grains
w    = worley(scale=30, bend=0.7, seed=1)
v    = worley(scale=74, bend=0.7, seed=2)
pick = fbm(freq=8, octaves=3, seed=3).smoothstep(0.46, 0.5)
r    = mix(tile_random(w.id, seed=4).value, tile_random(v.id, seed=5).value, pick)
e    = mix(w.border, v.border * 0.9, pick)
d    = fine_detail(size=0.01, specks=0.45, pits=0.5, seed=6)
body = ramp(r, [(0, "#b98955"), (0.4, "#cda068"), (0.75, "#a67243"), (1, "#d9b27c")])
body = mix(body, "#5f3d24", (r - 1 + dark_share).smoothstep(0, 0.03) * 0.85) * (0.5 + d.tone)
pit  = (0.07 - e).smoothstep(0, 0.07) * fbm(freq=30, octaves=5, gain=0.7, seed=7).smoothstep(0.35, 0.6)
material(relief=0.003, tile_size=0.4, base=surface(albedo=mix(body, "#4a2f1b", pit * 0.7), roughness=0.84 + 0.08 * d.tone, height=0.6 + 0.12 * r + 0.16 * d.height - 0.35 * pit))
