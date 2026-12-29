# Litema mud wall, 1.6 m across: southern African house wall, wet clay combed by finger and fork into fields of turning lines, earth red, white and slate
fresh = 0.6        # strength of the earth colours
cracks = 0.3       # drying cracks
@pixel(units=4, out="g id tone")
def lay(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i, y - j
    if i % 2 == 1:
        px = 1 - px
    if j % 2 == 1:
        py = 1 - py
    r = hypot(px, py)
    q = hypot(1 - px, 1 - py)
    n = 0.012 * fbm(x, y, 0.3, 0.3, 6)
    t = 0
    v = r
    if q < 0.62:
        t, v = 1, (px - py) * 0.7071
        if q < 0.30:
            t, v = 2, q
    elif r > 0.62:
        t, v = 3, atan2(py, px) * 0.62
    g = 0.5 + 0.5 * cos(6.2831853 * (v + n) * 15)
    e = min(abs(q - 0.62), min(abs(q - 0.30), abs(r - 0.62) + 9 * (q < 0.62)))
    return g * smoothstep(e, 0.008, 0.03), 1 + i + 4 * j, t
w    = lay()
wob  = fbm(freq=30, octaves=5, gain=0.65, seed=1341)
d    = fine_detail(size=0.025, specks=0.5, pits=0.4, cracks=0.2, seed=1342)
soft = fbm(freq=5, octaves=8, gain=0.66, seed=1343)
rid  = (w.g + 0.4 * (wob - 0.5)).clamp()
crk  = fractures(mode="network", scale=7, width=0.0025, wiggle=0.7, branches=0.8, seed=1344).depth * cracks
earth = ramp(w.tone / 3, [(0, "#a5563a"), (0.33, "#d8cdb6"), (0.66, "#4d5058"), (1, "#c08a4c")], interpolation="constant")
wall = mix("#a88865", earth, 0.35 + 0.65 * fresh) * (0.55 + 0.3 * rid + 0.5 * d.tone) * (0.85 + 0.3 * soft)
wall = mix(wall, "#4b3626", 0.8 * crk)
material(relief=0.011, tile_size=1.6, base=surface(albedo=wall, roughness=0.95, height=0.75 * rid + 0.25 * soft + 0.08 * d.height - 0.3 * crk))
