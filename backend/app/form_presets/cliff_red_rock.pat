# Red rock face, 3 m across: fissured iron-red face
broken = 0.6       # depth of the fissures
flow = vec2(fbm(freq=3, octaves=4, gain=0.5, seed=1) - 0.5, fbm(freq=3, octaves=4, gain=0.5, seed=2) - 0.5)
a    = warp(worley(scale=6, stretch=2, along="y", bend=0.5, seed=3).border, by=flow, amount=0.1)
b    = warp(worley(scale=17, bend=0.5, seed=4).border, by=flow, amount=0.06)
q    = tile_random(worley(scale=6, stretch=2, along="y", bend=0.5, seed=3).id, seed=5).value
rock = fbm(freq=8, octaves=9, gain=0.62, mode="ridged", seed=6)
d    = fine_detail(size=0.03, specks=0.45, pits=0.35, cracks=0.3, seed=7)
h    = 0.35 * a.smoothstep(0, 0.2) * broken + 0.2 * b.smoothstep(0, 0.15) + 0.2 * q.blur(0.004) + 0.35 * rock
col  = palette(colors=[(0.0, "#94462c"), (0.33, "#a8573a"), (0.67, "#7f3821"), (1.0, "#bb6d4e")], size=0.2, speckle=0.4, seed=8) * (0.35 + 0.4 * h + 0.75 * d.tone)
material(relief=0.07, tile_size=3, base=surface(albedo=col, roughness=0.93, height=h + 0.05 * d.height))
