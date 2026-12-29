# Blue poison dart frog, 3 cm across: electric blue granular skin with inky pools and dots, wet as lacquer
ink = 0.5          # share of black
flow = vec2(fbm(freq=5, octaves=2, gain=0.4, seed=1641) - 0.5, fbm(freq=5, octaves=2, gain=0.4, seed=1642) - 0.5)
z    = warp(fbm(freq=4, octaves=2, gain=0.35, seed=1643), by=flow, amount=0.06)
spot = scatter(count=90, evenness=0.6, size=0.028, scale=(0.25, 1), value=(1, 1), outline="natural", rough=0.2, softness=0.6, seed=1644).height
gr   = worley(scale=64, bend=0.25, seed=1645)
dome = (1 - 1.5 * gr.f1).clamp()
blk  = max((z - 0.72 + 0.28 * ink).smoothstep(0, 0.02), spot.smoothstep(0.35, 0.5))
wide = fbm(freq=2, octaves=4, gain=0.5, seed=1646)
blue = ramp(0.6 * wide + 0.35 * dome, [(0.2, "#1645b8"), (0.5, "#2478e0"), (0.8, "#5cb8ee")])
col  = mix(blue, mix("#1f2130", "#34364a", dome), blk)
material(relief=0.018, tile_size=0.03, base=surface(albedo=col, roughness=0.12 + 0.14 * (1 - dome), height=0.4 * dome + 0.35 * wide))
