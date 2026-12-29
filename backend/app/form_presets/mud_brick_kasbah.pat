# Mud-brick wall, 1.6 m across: hand-cast blocks slumped and rounded by rain, chaff in the clay, mud mortar of the same earth
worn = 0.6         # how far the rain has rounded it
t    = tiles(count=(4, 9), row_offset=0.5, gap=0.012, bevel=0.02, height_var=0.5, row_jitter=0.2, size_var=0.25, corner=0.012, wear=0.9, seed=1)
soft = fbm(freq=9, octaves=8, gain=0.66, seed=3)
chaff = scratches(count=1200, length=(0.006, 0.03), width=0.0018, angle_spread=180, curve=0.3, profile="round", seed=4)
run  = aniso_noise(scale=(50, 6), octaves=4, gain=0.65, seed=5)
d    = fine_detail(id=t.id, size=0.03, specks=0.5, pits=0.55, cracks=0.4, seed=6)
h    = t.height.blur(0.002 + 0.006 * 0.6)
earth = palette(id=t.id, colors=[(0, "#a07650"), (0.5, "#b68c62"), (0.8, "#8f6845"), (1, "#c7a27a")], size=0.14, seed=7) * (0.5 + d.tone)
earth = mix(earth, "#d9c08f", chaff.smoothstep(0.3, 0.7) * 0.6)
material(relief=0.026, tile_size=1.6, base=surface(albedo=mix(earth, "#8b6846", (1 - h) * 0.45), roughness=0.95, height=0.5 * h + 0.3 * worn * soft + 0.08 * run + 0.1 * d.height))
