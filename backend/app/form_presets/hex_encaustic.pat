# Cement hexagons, 1.4 m across: three pigments laid at random, worn matt in the walked places, hairline joints
worn = 0.45        # how far feet have paled the pattern
t    = hex(count=(7, 8), gap=0.0025, bevel=0.003, height_var=0.08, wear=0.5, seed=1)
r    = tile_random(t.id, seed=2).value
d    = fine_detail(id=t.id, size=0.05, specks=0.45, pits=0.35, cracks=0.25, seed=3)
walk = fbm(freq=3, octaves=8, gain=0.66, seed=4).smoothstep(0.4, 0.68)
face = t.height.smoothstep(0.03, 0.2)
clay = ramp(r, [(0, "#2f3d45"), (0.34, "#c8bda6"), (0.68, "#a35a3c")], interpolation="constant") * (0.55 + 0.9 * d.tone)
star = (0.33 - abs(t.uv.x - 0.5) - abs(t.uv.y - 0.5)).smoothstep(0, 0.008)
two  = mix(clay, ramp(tile_random(t.id, seed=2).value, [(0, "#c8bda6"), (0.34, "#2f3d45"), (0.68, "#d8cfba")], interpolation="constant") * (0.6 + 0.8 * d.tone), star)
pale = mix(two, "#b5ac9c", walk * worn * (0.4 + 0.6 * d.tone))
joint = mix("#4e4a44", "#746e64", d.tint)
material(relief=0.003, tile_size=1.4, base=surface(albedo=mix(joint, pale * (1 - 0.5 * d.pits), face),
    roughness=mix(0.94, 0.72 - 0.2 * walk + 0.1 * d.tone, face), height=0.8 * t.height + 0.12 * d.height - 0.05 * walk))
