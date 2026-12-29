# Oatmeal stoneware glazed tile, 60 cm across: in small squares, iron specks in a satin glaze
vary  = 0.5        # how much one tile differs from the next
iron  = 0.5        # iron specks
t    = tiles(count=(9, 9), row_offset=0, gap=0.005, bevel=0.0052, height_var=0.08, wear=0.3, seed=1)
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
flow = fbm(freq=12, octaves=6, gain=0.62, seed=4)
d    = fine_detail(id=t.id, size=0.02, specks=0.35, pits=0.2, seed=5)
face = t.height.smoothstep(0.04, 0.35)
tone = (0.5 + vary * (r - 0.5) + 0.45 * (flow - 0.5)).clamp()
glaze = ramp(tone, [(0.0, "#b5a488"), (0.33, "#c4b59b"), (0.67, "#d3c6ae"), (1.0, "#dfd4c0")]) * (0.8 + 0.4 * d.tone)
spot = scatter(count=900, size=0.0035, scale=(0.2, 1), rough=0.8, seed=6)
glaze = mix(glaze, "#5a3d28", spot * iron)
grout = mix("#8d877c", "#b9b3a6", fbm(freq=110, octaves=4, gain=0.85, seed=8))
material(relief=0.008, tile_size=0.6, base=surface(albedo=mix(grout, glaze, face), roughness=mix(0.9, 0.32 + 0.12 * d.tone, face), height=0.82 * t.height + 0.1 * q * face + 0.03 * flow * face))
