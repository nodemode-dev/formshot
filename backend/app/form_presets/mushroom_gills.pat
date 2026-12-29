# Mushroom gills, 8 cm across: thin fleshy blades side by side, short ones slipped between, torn edges, spore-brown depths
spores = 0.5       # brown in the depths
g    = warp(waves(shape="triangle", freq=(30, 0)), amount=0.014, freq=6, octaves=4, seed=1)
s    = warp(waves(shape="triangle", freq=(60, 0), phase=0.25), amount=0.014, freq=6, octaves=4, seed=1)
part = aniso_noise(scale=(60, 5), octaves=2, seed=2).smoothstep(0.45, 0.6)
fib  = aniso_noise(scale=(256, 30), octaves=4, gain=0.7, seed=3)
nick = fbm(freq=40, octaves=5, gain=0.7, seed=4)
h    = max(g.pow(1.6), 0.7 * s.pow(2) * part) * (0.85 + 0.25 * nick)
col  = mix(mix("#6b4630", "#a67c5c", 1 - spores), "#ead3b8", h.smoothstep(0.05, 0.75)) * (0.82 + 0.3 * fib)
material(relief=0.045, tile_size=0.08, base=surface(albedo=col, roughness=0.7, height=h + 0.02 * fib))
