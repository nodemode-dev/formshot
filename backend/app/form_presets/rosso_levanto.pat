# Rosso Levanto, 1.5 m across: wine-red islands afloat in white and green calcite, broken and healed again
flood = 0.45       # how much calcite lies between the islands
flow = vec2(fbm(freq=3, octaves=7, gain=0.6, seed=1) - 0.5, fbm(freq=3, octaves=7, gain=0.6, seed=2) - 0.5)
c1   = worley(scale=5, bend=0.8, seed=3)
isle = warp(c1.border, by=flow, amount=0.16)
bit  = warp(worley(scale=17, bend=0.7, seed=4).border, by=flow, amount=0.12)
some = fbm(freq=4, octaves=8, gain=0.65, seed=5)
gap  = max((0.02 + 0.2 * flood * some - isle).smoothstep(0, 0.05), (0.09 * some - bit).smoothstep(0, 0.04) * some.smoothstep(0.45, 0.65))
d    = fine_detail(size=0.02, specks=0.45, pits=0.05, seed=6)
red  = palette(colors=[(0, "#4e1f24"), (0.4, "#6d2b2d"), (0.7, "#8a4442"), (1, "#3a1a20")], size=0.16, seed=7) * (0.5 + d.tone)
calc = palette(colors=[(0, "#d8d2c6"), (0.5, "#b9c4b2"), (0.8, "#8fa18c"), (1, "#e6e0d5")], size=0.07, seed=8) * (0.6 + 0.8 * d.tone)
material(relief=0.0006, tile_size=1.5, base=surface(albedo=mix(red, calc, gap), roughness=0.12 + 0.1 * d.tone, height=0.5 + 0.12 * d.height))
