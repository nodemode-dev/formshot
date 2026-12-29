# Dyed ply swirls, 20 cm across: layers of bright dyed veneer sanded into rolling contour lines like an old skateboard made into a bowl
relief_= 0.5  # how deep it is carved
gloss = 0.7  # polish
dish = warp(fbm(freq=2, octaves=2, gain=0.3, seed=1982), amount=0.05, freq=2, octaves=1, seed=5924)
ply  = dish * 24
f    = ply.fract()
n    = ply - f
g    = aniso_noise(scale=(6, 200), octaves=4, gain=0.7, seed=5290)
g2   = aniso_noise(scale=(200, 6), octaves=4, gain=0.7, seed=7575)
odd  = ((n / 2).fract() - 0.25).smoothstep(0, 0.1)
dye  = ramp((n / 7).fract(), [(0, "#e0c294"), (0.14, "#c23b32"), (0.28, "#e6cda2"), (0.42, "#2f8f8c"), (0.56, "#dfc090"), (0.7, "#e0a02f"), (0.85, "#4a4f9a")], interpolation="constant")
wood = dye * (0.68 + 0.5 * mix(g, g2, odd))
glue = f.smoothstep(0.1, 0.02)
material(relief=0.03, tile_size=0.2, base=surface(albedo=mix(wood, "#2f2019", glue * 0.7), roughness=0.45 - 0.36 * gloss + 0.05 * g, height=dish * (0.4 + 1.6 * relief_) + 0.02 * g))
