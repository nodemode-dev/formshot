# Deer antler, 6 cm across: rough brown antler with long guttered grooves and rows of bony beads rubbed pale
rubbed = 0.6       # rubbed pale on the ridges
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=2571) - 0.5, 0.2 * (fbm(freq=3, octaves=3, gain=0.5, seed=2572) - 0.5))
gut  = warp(aniso_noise(scale=(16, 3), octaves=3, gain=0.5, seed=2573), by=flow, amount=0.12)
bead = warp(worley(scale=22, stretch=2, along="y", bend=0.4, seed=2574).f1, by=flow, amount=0.12)
kn   = (1 - 1.5 * bead).clamp() * gut.smoothstep(0.42, 0.62)
fib  = warp(aniso_noise(scale=(140, 8), octaves=4, gain=0.7, seed=2575), by=flow, amount=0.12)
fine = fbm(freq=90, octaves=5, gain=0.8, seed=2576)
h    = 0.6 * gut.smoothstep(0.25, 0.7) + 0.4 * kn + 0.08 * fib
pale = (h - 0.62).smoothstep(0, 0.22)
col  = mix("#4a3423", "#8f6e49", 0.5 * fib + 0.4 * h + 0.15 * fine)
col  = mix(col, mix("#cbb285", "#efe0bd", fine), pale * rubbed)
material(relief=0.06, tile_size=0.06, base=surface(albedo=col, roughness=0.72 - 0.25 * pale * rubbed + 0.1 * fine, height=h + 0.03 * fine))
