# Spacecraft hull, 4 m across: clean white plates with blue status lights
lights = 0.6       # brightness of the lights
worn  = 0.1       # scraped edges
big  = ashlar(count=(3, 4), course_var=0.6, length_var=0.6, gap=0.004, bevel=0.003, height_var=0.5, seed=1)
sml  = ashlar(count=(7, 11), course_var=0.6, length_var=0.7, gap=0.0018, bevel=0.0015, height_var=0.5, seed=2)
r, q = tile_random(big.id, seed=3).value, tile_random(sml.id, seed=4).value
det  = (0.5 - r).smoothstep(0, 0.01)
h    = 0.5 * big.height + 0.12 * r + det * (0.14 * sml.height * (0.5 + q) - 0.06)
lamp = tiles(count=(48, 64), gap=0.0035, bevel=0.0005, seed=5)
on   = (tile_random(lamp.id, seed=6).value - 0.972).smoothstep(0, 0.001) * lamp.height.smoothstep(0.4, 0.8) * (1 - det)
soft = fbm(freq=6, octaves=8, gain=0.68, seed=7)
d    = fine_detail(size=0.01, specks=0.3, pits=0.1, seed=8)
edge = max(1 - big.height.smoothstep(0.5, 1), det * (1 - sml.height.smoothstep(0.4, 1)))
bare = (edge * soft - 0.74 + 0.45 * worn).smoothstep(0, 0.05).threshold(0.5)
col  = mix("#c4c7ca", "#dfe1e3", (0.4 * r + 0.3 * q + 0.3 * d.tone).clamp()) * (0.88 + 0.2 * soft)
material(relief=0.05, tile_size=4, base=surface(albedo=mix(col, "#8f9193", bare), metallic=bare, roughness=0.45 + 0.15 * soft, height=h, emissive="#5ac8ff" * (on * lights * 3)))
