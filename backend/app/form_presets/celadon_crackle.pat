# Celadon wall tiles, 60 cm across: grey-green glaze over a net of tea-stained crackle, coarse and fine
crackle = 0.6      # how strongly the crackle is stained
t    = tiles(count=(4, 4), gap=0.004, bevel=0.009, height_var=0.06, wear=0.3, seed=1)
r    = tile_random(t.id, seed=2).value
net  = fractures(mode="network", scale=26, width=0.0016, wiggle=0.25, branches=0.2, rough=0.1, seed=3)
fine = fractures(mode="network", scale=32, width=0.0009, wiggle=0.2, branches=0, rough=0.1, seed=4)
flow = fbm(freq=6, octaves=6, gain=0.6, seed=5)
face = t.height.smoothstep(0.03, 0.15)
glaze = ramp(0.5 * flow + 0.3 * r + 0.25 * t.edge, [(0.1, "#a9bfa5"), (0.45, "#8cab95"), (0.8, "#6b9183"), (1, "#547a70")])
lines = max(net.depth.smoothstep(0.1, 0.5), 0.55 * fine.depth.smoothstep(0.1, 0.5)) * (0.55 + 0.45 * flow.smoothstep(0.3, 0.6))
stain = mix(glaze, "#5a4632", lines * crackle)
grout = mix("#7d776b", "#a29b8d", fbm(freq=110, octaves=4, gain=0.85, seed=6))
material(relief=0.005, tile_size=0.6, base=surface(albedo=mix(grout, stain, face),
    roughness=mix(0.9, 0.1 + 0.1 * flow + 0.1 * lines, face), height=0.95 * t.height + 0.05 * flow - 0.012 * lines))
