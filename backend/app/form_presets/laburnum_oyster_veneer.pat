# Laburnum oyster veneer, 50 cm across: branches sliced like oysters, dark olive rings in cream bark edges, fitted together on a cabinet door
polish= 0.6  # French polish
crack = 0.3  # fine shrinkage cracks
@helper
def hexcell(x, y, N, R):
    """nearest centre of a honeycomb, N across and R rows: way from it, column, row"""
    z = y * R / units
    X = x * N / units
    best, dx, dy, ci, cj = 9, 0, 0, 0, 0
    for m in range(2):
        j = 2 * round((z - m) / 2) + m
        i = round(X - 0.5 * m)
        px, py = X - i - 0.5 * m, (z - j) * 0.866
        if hypot(px, py) < best:
            best, dx, dy, ci, cj = hypot(px, py), px, py, i % N, j % R
    return dx, dy, ci, cj

@pixel(units=5, out="height id ring rad ang")
def oyster(x, y):
    dx, dy, i, j = hexcell(x, y, 5, 6)
    me = i + 5 * j
    a = rnd(me, 1, 331) * 3.14159
    ox, oy = dx - 0.12 * (rnd(me, 2, 331) - 0.5), dy - 0.12 * (rnd(me, 3, 331) - 0.5)
    p, q = ox * cos(a) + oy * sin(a), oy * cos(a) - ox * sin(a)
    r = hypot(p, q * (1.15 + 0.3 * rnd(me, 4, 331))) + 0.025 * noise(p + 3 * me, q, 0.35, 0.35, 332) + 0.004 * fbm(p + 3 * me, q, 0.08, 0.08, 333, 3)
    e = 0.5 - max(abs(dx), max(abs(dx * 0.5 + dy * 0.866), abs(dx * 0.5 - dy * 0.866)))
    return smoothstep(e, 0.002, 0.012), 1 + me, r * (15 + 7 * rnd(me, 5, 331)), r, atan2(q, p) / 6.28319 + 0.5
o    = oyster()
r    = tile_random(o.id, seed=7398).value
late = o.ring.fract().smoothstep(0.2, 0.9)
rays = fbm(freq=60, octaves=4, gain=0.8, seed=2900)
sapw = (o.rad - 0.46 - 0.06 * r).smoothstep(0, 0.02)
gash = (0.012 - (o.ang * 7 + r).fract().sub(0.5).abs() * o.rad * 0.9).smoothstep(0, 0.01) * (0.33 - o.rad).smoothstep(0, 0.1) * o.rad.smoothstep(0.02, 0.06)
heart = mix(mix("#a08447", "#4a3719", late), mix("#a8713c", "#53301a", late), r)
sapc = mix("#e2cd95", "#c8a866", late)
wood = mix(heart, sapc, sapw) * (0.75 + 0.5 * rays)
wood = mix(wood, "#231810", (gash * (0.3 + crack)).clamp())
material(relief=0.0008, tile_size=0.5, base=surface(albedo=mix("#2b2016", wood, o.height), roughness=0.4 - 0.26 * polish + 0.1 * late, height=0.7 * o.height + 0.06 * late + 0.1 * r - 0.15 * gash * crack))
