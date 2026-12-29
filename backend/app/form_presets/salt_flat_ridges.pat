# Salt pan, 3 m across: white crust pushed up into thin ridges that meet in polygons, crystals sparkling on the rims, pink brine shade
brine = 0.35       # pink-grey damp in the pans
w    = worley(scale=6, bend=0.45, seed=1)
edge = warp(w.border, amount=0.03, freq=9, octaves=5, seed=2)
ridge = (0.09 - edge).smoothstep(0, 0.09)
cryst = worley(scale=110, bend=0.3, seed=3)
q    = tile_random(cryst.id, seed=4).value
fine = fbm(freq=60, octaves=6, gain=0.8, seed=5)
soft = fbm(freq=5, octaves=7, gain=0.64, seed=6)
lump = ridge * (0.5 + 0.7 * fbm(freq=30, octaves=5, gain=0.7, seed=7))
salt = mix("#cfcbc6", "#f2f0ec", 0.4 * fine + 0.3 * q + 0.3 * lump)
salt = mix(salt, "#c79f94", (soft.smoothstep(0.45, 0.7) * (1 - ridge)) * brine)
material(relief=0.02, tile_size=3.0, base=surface(albedo=salt, roughness=0.72 - 0.3 * (q - 0.75).smoothstep(0, 0.25) - 0.15 * soft.smoothstep(0.5, 0.7) * (1 - ridge), height=0.75 * lump + 0.12 * fine + 0.08 * q + 0.1 * soft))
