# Scagliola tabletop, 60 cm across: black ground inlaid with coral, ochre and green stars and bands, polished flat
@pixel(units=3, out="kind")
def inlay(x, y):
    px, py = x - floor(x) - 0.5, y - floor(y) - 0.5
    r, a = hypot(px, py), atan2(py, px)
    m = max(abs(px), abs(py))
    k = 0
    if m > 0.455:
        k = 1
        f = (abs(px) + abs(py) - m) * 12
        if m > 0.47 and f - floor(f) > 0.5:
            k = 4
    sec = abs(a * 8 / 6.2832 - floor(a * 8 / 6.2832 + 0.5)) * 2
    star = 0.4 - 0.23 * sec
    if r < star:
        k = 2
        g = a * 8 / 6.2832 - floor(a * 8 / 6.2832 + 0.5)
        if g > 0:
            k = 3
    if abs(r - 0.425) < 0.012 and m < 0.455:
        k = 4
    if r < 0.09:
        k = 1
    if r < 0.05:
        k = 4
    return k
k    = inlay()
vein = warp(fbm(freq=6, octaves=8, gain=0.6, mode="ridged", seed=1), amount=0.05, freq=6, octaves=4, seed=2)
cloud = fbm(freq=10, octaves=7, gain=0.65, seed=3)
veiny = 0.5        # veins in the coloured pastes
def paste(a, b, v):
    return mix(mix(a, b, cloud), v, vein.smoothstep(0.7, 1) * veiny)
c0, c1, c2, c3, c4 = paste("#1d1c1e", "#34322f", "#a39c8e"), paste("#b98a3a", "#d8b062", "#f0e0b4"), paste("#a63f30", "#cc6a50", "#f0cdb8"), paste("#7a241f", "#9c3c30", "#dca08c"), paste("#e0d8c6", "#f1ebdd", "#a8a294")
n    = k.kind
@pixel(units=1, out="color")
def inlaid(x, y):
    v = n(x, y)
    if v < 0.5:
        return c0
    if v < 1.5:
        return c1
    if v < 2.5:
        return c2
    if v < 3.5:
        return c3
    return c4
col  = inlaid().color
material(relief=0.0004, tile_size=0.6, base=surface(albedo=col, roughness=0.1 + 0.08 * cloud, height=0.5 + 0.2 * cloud))
