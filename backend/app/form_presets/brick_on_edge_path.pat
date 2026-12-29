# Brick-on-edge path, 1.3 m across: bricks set on edge, foot-worn clay, mossy joints
moss  = 0.3        # moss in the joints
worn  = 0.5        # polish by feet and wheels
t    = tiles(count=(4, 22), row_offset=0.5, gap=0.004, bevel=0.005, height_var=0.3, wear=0.7, seed=1)
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
d    = fine_detail(id=t.id, size=0.03, specks=0.55, pits=0.35, seed=4)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=5)
lump = fbm(freq=26, octaves=5, gain=0.6, seed=6)
face = t.height.smoothstep(0.06, 0.35)
stone = ramp(r, [(0.0, "#8c4a35"), (0.33, "#a05c45"), (0.67, "#743b2b"), (1.0, "#b5745a")]) * (0.5 + d.tone)
grow = (soft - 0.72 + 0.45 * moss).smoothstep(0, 0.1)
fuzz = fbm(freq=100, octaves=5, gain=0.95, seed=8)
sand = mix(mix("#6b6152", "#9d917b", d.tint), mix("#3b4a1c", "#86993f", fuzz), grow)
walk = fbm(freq=3, octaves=6, gain=0.6, seed=9).smoothstep(0.35, 0.65) * worn
material(relief=0.014, tile_size=1.3, base=surface(albedo=mix(sand, stone, face), roughness=mix(0.95, 0.84 - 0.4 * walk, face), height=mix(0.2 + 0.1 * fuzz * grow, 0.7 * t.height + 0.12 * q + 0.1 * lump, face) + 0.05 * d.height))
