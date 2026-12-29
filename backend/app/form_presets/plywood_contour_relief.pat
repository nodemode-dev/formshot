# Contour-carved plywood, 60 cm across: a hilly landscape milled in steps, every ply showing as a light or dark line round the slopes
steps = 14  # number of steps (8 to 20)
stain = 0.3  # dust and handling
hill = warp(fbm(freq=2, octaves=2, gain=0.25, seed=4011), amount=0.03, freq=2, octaves=1, seed=5765).auto_levels()
lvl  = hill * steps
f    = lvl.fract()
n    = (lvl - f) / steps
wall = f.smoothstep(0.2, 0.02)
odd  = ((lvl - f) / 2).fract().smoothstep(0.2, 0.3)
g1   = aniso_noise(scale=(6, 220), octaves=4, gain=0.7, seed=6831)
g2   = aniso_noise(scale=(220, 6), octaves=4, gain=0.7, seed=7906)
g    = mix(g1, g2, odd)
d    = fine_detail(size=0.02, specks=0.25, pits=0.15, seed=2628)
top  = mix(mix("#d2ae7b", "#ebd3a8", g), mix("#b98c58", "#d3ab75", g), odd) * (0.8 + 0.4 * d.tone)
soil = fbm(freq=4, octaves=7, gain=0.62, seed=414).smoothstep(0.45, 0.75) * stain
material(relief=0.07, tile_size=0.6, base=surface(albedo=mix(mix(top, "#6e4825", wall * 0.75), "#a08a6c", soil * 0.4), roughness=0.6 + 0.1 * wall, height=n + 0.9 * f.smoothstep(0, 0.2) / steps + 0.004 * g))
