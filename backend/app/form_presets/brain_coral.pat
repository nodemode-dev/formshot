# Brain coral, 20 cm across: meandering ridges with toothed sides, olive tops, pale green valleys
ripple = 0.6       # teeth on the ridges
flow = vec2(fbm(freq=5, octaves=2, gain=0.4, seed=1) - 0.5, fbm(freq=5, octaves=2, gain=0.4, seed=2) - 0.5)
hill = warp(fbm(freq=7, octaves=1, seed=3), by=flow, amount=0.06)
wind = 0.5 + 0.5 * sin(hill * 6.2832 * 4.5)
ridge = wind.smoothstep(0.25, 0.75)
teeth = worley(scale=90, bend=0.3, seed=4)
tooth = (1 - teeth.f1).clamp()
groove = (0.08 - abs(wind - 0.97)).smoothstep(0, 0.08)
side = ridge * (1 - ridge) * 4
fine = fbm(freq=100, octaves=4, gain=0.85, seed=5)
col  = mix("#a9b98a", "#7d6a34", ridge) * (0.7 + 0.35 * tooth + 0.2 * fine)
material(relief=0.022, tile_size=0.2, base=surface(albedo=mix(col, "#5a4a22", groove * 0.5), roughness=0.62 + 0.12 * fine, height=0.8 * ridge + 0.14 * ripple * tooth * (0.4 + side) - 0.1 * groove + 0.02 * fine))
