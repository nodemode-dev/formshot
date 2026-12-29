# Aluminium honeycomb core, 12 cm across: thin foil walls round deep cells, doubled where strips were glued, dented lips
wall = 0.05        # thickness of the foil (0 to 0.1)
h    = hex(count=(9, 10), gap=0.0045, bevel=0.0015, wear=0.2, seed=1)
r    = tile_random(h.id, seed=2).value
edge = 1 - h.height.smoothstep(0.2, 0.8)
fine = aniso_noise(scale=(200, 30), octaves=3, gain=0.7, seed=3)
dent = fbm(freq=14, octaves=5, gain=0.6, seed=4)
deep = min(min(h.uv.x, 1 - h.uv.x), min(h.uv.y, 1 - h.uv.y)).smoothstep(0, 0.35)
floor_ = mix("#a0a3a6", "#85888b", deep) * (0.85 + 0.2 * r)
material(relief=0.06, tile_size=0.12, base=surface(albedo=mix(floor_, mix("#b4b7b9", "#dcdee0", fine), edge), metallic=1, roughness=mix(0.55, 0.26 + 0.1 * fine, edge), height=mix(0.05 + 0.05 * r, 0.9 + wall + 0.08 * dent, edge)))
