# Blue cheese, 10 cm across: crumbly ivory paste run through with blue-green mould veins and small holes
blue = 0.5         # share of blue mould
depth = 0.5        # depth of the relief
soft = fbm(freq=6, octaves=6, gain=0.62, seed=348)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=358)
vein = fractures(mode="network", scale=4, width=0.03, wiggle=1, branches=0.8, seed=368).depth
spot = colonies(size=0.07, amount=0.1 + 0.25 * blue, edge=0.8, porosity=0.4, seed=378)
pit  = scatter(count=60, size=0.034, scale=(0.15, 1), softness=0.6, outline="natural", rough=0.9, seed=388)
crumb = warp(worley(scale=36, bend=0.7, seed=398).border, amount=0.01, seed=408).smoothstep(0, 0.4)
hole = pit.height.smoothstep(0.1, 0.5)
mould = (max(vein * soft.smoothstep(0.35, 0.6), 0.9 * spot.mask) * (0.6 + 0.8 * fine) + 0.5 * hole).clamp()
paste = ramp(0.45 * soft + 0.3 * crumb + 0.25 * fine, [(0.15, "#dcc48c"), (0.5, "#ecdfb8"), (0.9, "#f0ead6")])
blues = ramp(0.6 * fine + 0.4 * soft, [(0.2, "#33454c"), (0.5, "#56716f"), (0.8, "#8aa18a")])
material(relief=0.014, tile_size=0.1, base=surface(albedo=mix(paste, blues, mould.smoothstep(0.15, 0.7) * 0.9),
    roughness=0.42 + 0.3 * mould + 0.1 * fine, height=(0.55 + 0.2 * soft + 0.12 * crumb - 0.35 * hole - 0.12 * vein + 0.06 * fine) * (0.4 + 1.2 * depth)))
