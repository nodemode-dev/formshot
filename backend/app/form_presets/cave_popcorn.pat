# Cave popcorn, 30 cm across: knobbly white and tan calcite grown in clusters on cave walls, little stalked knobs on larger ones

knobs = 0.6        # small knobs on the large ones
a = worley(scale=9, jitter=0.9, seed=1211)
b = worley(scale=24, jitter=0.9, seed=1212)
c = worley(scale=60, seed=1213)
ra, rb = tile_random(a.id, seed=1214).value, tile_random(b.id, seed=1215).value
ha = (1 - (a.f1 / (0.45 + 0.25 * ra)).pow(2)).clamp().pow(0.5)
hb = (1 - (b.f1 / (0.4 + 0.25 * rb)).pow(2)).clamp().pow(0.5)
hc = (1 - (c.f1 / 0.55).pow(2)).clamp().pow(0.5)
high = 0.55 * ha * (0.5 + 0.5 * ra) + (0.12 + 0.2 * knobs) * hb * (0.4 + 0.6 * rb) + 0.07 * hc
d = fine_detail(size=0.02, specks=0.5, pits=0.12, seed=1216)
tip = high.smoothstep(0.35, 0.85)
hue = palette(colors=[(0, "#d2bd98"), (0.45, "#e2d3b6"), (0.75, "#b8966a"), (0.92, "#efe8d9")], size=0.2, seed=1217)
stone = mix(hue * 0.6, mix(hue, "#efe9dc", 0.6), tip) * (0.64 + 0.72 * d.tone)
material(relief=0.12, tile_size=0.3, base=surface(albedo=stone, roughness=0.5 + 0.2 * d.tone, height=high + 0.03 * d.height))
