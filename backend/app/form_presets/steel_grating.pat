# Floor grating, 40 cm across: upright bearing bars, twisted cross rods, teeth on top, hot-dipped and scuffed
@pixel(units=12, out="height kind id")
def grate(x, y):
    i = floor(x)
    a = abs(x - i - 0.5)
    h, k, me = 0, 0, 0
    q = y / 4
    j = floor(q)
    b = (q - j - 0.5) * 4
    tw = 0.12 + 0.05 * sin(x * 6.2832 * 2)
    if abs(b) < tw:
        h, k, me = 0.62 + 0.12 * sqrt(1 - (b / tw) ** 2), 1, 40 + j
    if a < 0.13:
        tooth = abs((y * 3) - floor(y * 3) - 0.5) * 2
        z = 0.78 + 0.22 * smoothstep(tooth, 0.25, 0.7)
        if z > h:
            h, k, me = z * smoothstep(a, 0.13, 0.115), 0, 1 + i
    return h, k, me
g    = grate()
scuffs = 0.5       # bright wear on the teeth
on   = g.height.smoothstep(0.1, 0.3)
d    = fine_detail(size=0.02, specks=0.35, pits=0.2, seed=2)
r    = tile_random(g.id, seed=3).value
walk = fbm(freq=4, octaves=6, gain=0.62, seed=4).smoothstep(0.35, 0.65)
rub  = g.height.smoothstep(0.92, 0.99) * walk * scuffs
material(relief=0.05, tile_size=0.4, base=surface(albedo=mix(mix("#8f9598", "#b7bcbe", 0.6 * d.tone + 0.4 * r), "#d8dadb", rub), metallic=on.threshold(0.5), roughness=0.5 + 0.14 * d.tone - 0.24 * rub, height=g.height + 0.015 * d.height, opacity=on))
