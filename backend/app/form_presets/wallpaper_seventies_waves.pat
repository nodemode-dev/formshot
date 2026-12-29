# 1970s supergraphic wave wallpaper, 90 cm across: bands of brown, rust, orange and cream that swing round in half circles
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=4, out="color")
def drawn(x, y):
    x += 0.27
    Y = near(y - 1.35, 2)
    if Y < 0:
        r = hypot(near(x - 0.5, 2), Y)
    else:
        r = 1 - hypot(near(x - 1.5, 2), Y)
    c = "#ecdfbf"
    c = mix(c, "#4a2a1b", ink(0.44 - abs(r - 0.5)))
    c = mix(c, "#9c4421", ink(0.31 - abs(r - 0.55)))
    c = mix(c, "#dd7a2d", ink(0.22 - abs(r - 0.58)))
    c = mix(c, "#edb24d", ink(0.13 - abs(r - 0.61)))
    c = mix(c, "#ecdfbf", ink(0.05 - abs(r - 0.63)))
    e = 2
    if Y < 0:
        e = hypot(near(x - 1.5, 2), Y + 1)
    else:
        e = hypot(near(x - 0.5, 2), Y - 1)
    c = mix(c, "#4a2a1b", ink(0.3 - e))
    c = mix(c, "#dd7a2d", ink(0.2 - e))
    c = mix(c, "#ecdfbf", ink(0.09 - e))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=34)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=35)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=36), amount=0.04, freq=4, seed=37)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=38).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0033, tile_size=0.9, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.68 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
