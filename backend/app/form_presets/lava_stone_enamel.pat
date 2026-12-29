# Enamelled lava stone, 1 m across: long slabs in a stepped bond, petrol glaze sunk into the pores of the rock, crazed all over
pores = 0.5        # open pores of the rock
t    = tiles(count=(2, 6), row_offset=0.33, gap=0.002, bevel=0.003, seed=1)
hole = colonies(size=0.016, levels=3, amount=0.12 + 0.2 * pores, edge=0.5, lobes=0.3, form="patch", seed=2)
net  = fractures(mode="network", scale=32, width=0.0009, wiggle=0.3, branches=0.1, rough=0.2, seed=3).depth
flow = fbm(freq=9, octaves=7, gain=0.64, seed=4)
r    = tile_random(t.id, seed=5).value
face = t.height.smoothstep(0.1, 0.6)
glaze = ramp(0.55 * flow + 0.3 * r + 0.3 * hole.mask, [(0.15, "#4c8f98"), (0.45, "#23636f"), (0.75, "#123f4c"), (1, "#0a2530")])
pit  = hole.mask * hole.interior.smoothstep(0.2, 0.7)
col  = mix(mix(glaze, "#0b1a20", pit * 0.8), "#9ec4c4", net.smoothstep(0.2, 0.6) * 0.35)
material(relief=0.004, tile_size=1.0, base=surface(albedo=mix("#34322f", col, face),
    roughness=mix(0.9, 0.08 + 0.12 * flow + 0.25 * pit, face), height=0.8 * t.height + 0.08 * flow - 0.35 * pit))
