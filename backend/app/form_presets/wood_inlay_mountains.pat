# Mountain landscape in inlaid wood, 1.2 m across: ridge behind ridge from pale maple to black walnut, a round sun of padauk above
haze  = 0.3  # how far the hills fade
gloss = 0.4  # polish
@pixel(units=1, out="layer edge")
def hills(x, y):
    if y < 0.02 or y > 0.98:
        return 9, min(abs(y - 0.02), abs(y - 0.98))
    layer = 0
    e = min(y - 0.02, 0.98 - y)
    s = hypot(x - 0.62, y - 0.24) - 0.085
    if s < 0:
        layer = 8
    e = min(e, abs(s))
    for k in range(7):
        w = 0.34 - 0.03 * k
        top = 0.27 + 0.1 * k + (0.085 - 0.004 * k) * fbm(x, 0, w, 9, 911 + 23 * k, 5, 0.42) + 0.05 * noise(x, 0, 0.5, 9, 931 + k)
        if y > top:
            layer = k + 1
            e = min(0.98 - y, (y - top) * 0.75)
        else:
            e = min(e, (top - y) * 0.75)
    return layer, e
h_   = hills()
g    = warp(aniso_noise(scale=(6, 150), octaves=4, gain=0.7, seed=2593), amount=0.02, freq=3, octaves=2, seed=2055)
g2   = warp(aniso_noise(scale=(3, 60), octaves=4, gain=0.65, seed=8341), amount=0.05, freq=3, octaves=3, seed=1380)
odd  = ((h_.layer / 2).fract() - 0.25).smoothstep(0, 0.1)
line = mix(g, g2, odd)
tone = ramp(h_.layer / 9, [(0, "#ecdcb9"), (0.105, "#dcc196"), (0.215, "#cfa671"), (0.325, "#b98750"), (0.435, "#a0643a"), (0.545, "#80472b"), (0.655, "#5b3322"), (0.77, "#3a2620"), (0.88, "#b4482a"), (0.99, "#2b211d")], interpolation="constant")
wood = mix(tone, "#ddc7a2", haze * 0.5 * (1 - h_.layer / 9)) * (0.68 + 0.6 * line)
glue = h_.edge.smoothstep(0.0022, 0.0008)
material(relief=0.0005, tile_size=1.2, base=surface(albedo=mix(wood, "#2a1b12", glue * 0.75), roughness=0.46 - 0.3 * gloss + 0.08 * line, height=0.5 + 0.08 * line - 0.12 * glue))
