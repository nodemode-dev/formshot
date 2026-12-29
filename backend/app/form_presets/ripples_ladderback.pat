# Ladderback ripples, 90 cm across: big tidal ripples with a second set of tiny ones running across every trough like rungs
@pixel(units=1, out="ph a")
def big(x, y):
    c, s = 0, 0
    b = 1.8 * noise(x, y, 0.333, 0.333, 41)
    for i, j, w, p in ((8, 1, 1, 0.1), (9, 0, 0.5, 0.4), (7, 1, 0.4, 0.8)):
        q = 6.28318 * (i * x + j * y + p) + b
        c += w * cos(q)
        s += w * sin(q)
    return atan2(s, c) / 6.28318 + 0.5, hypot(c, s)
@pixel(units=1, out="ph a")
def small(x, y):
    c, s = 0, 0
    b = 2.5 * noise(x, y, 0.2, 0.2, 42)
    for i, j, w, p in ((1, 30, 1, 0.3), (-1, 31, 0.6, 0.6), (2, 29, 0.5, 0.1)):
        q = 6.28318 * (i * x + j * y + p) + b
        c += w * cos(q)
        s += w * sin(q)
    return atan2(s, c) / 6.28318 + 0.5, hypot(c, s)
rungs = 0.6        # height of the small ripples
b, s = big(), small()
c    = (1 - abs(b.ph * 2 - 1)).pow(1.3)
m    = (1 - abs(s.ph * 2 - 1)) * s.a.smoothstep(0.1, 0.7)
tro  = c.smoothstep(0.62, 0.2)
slow = fbm(freq=3, octaves=5, gain=0.5, seed=43)
sand = fbm(freq=128, octaves=5, gain=1.0, seed=44)
h    = 0.75 * c + 0.36 * rungs * m * tro + 0.25 * slow
wet  = (0.36 - h).smoothstep(0, 0.06)
col  = mix("#7a6b57", "#b19f82", (0.6 * c + 0.4 * m * tro + 0.2 * slow).smoothstep(0.1, 0.9)) * (0.7 + 0.55 * sand)
material(relief=0.04, tile_size=0.9, base=surface(albedo=mix(col, "#4e463b", wet * 0.5), roughness=mix(0.55 + 0.25 * c, 0.05, wet), height=max(h, 0.33) + 0.02 * sand))
