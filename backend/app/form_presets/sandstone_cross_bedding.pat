# Cross-bedded sandstone, 3 m across: frozen dunes, sweeping slanted layers cut off by the next set above, swirls of honey and pink
relief_ = 0.5      # how far the hard layers stand out
@pixel(units=1, out="lam id h")
def beds(x, y):
    Y = y + 0.05 * noise(x, y, 0.8, 0.8, 131) + 0.02 * noise(x, y, 0.35, 0.2, 132)
    rows = (0, 0.19, 0.31, 0.56, 0.72, 1)
    Y -= floor(Y)
    me, f, th = 0, 0, 0.2
    for i in range(5):
        if Y >= rows[i] and Y < rows[i + 1]:
            me, th = i, rows[i + 1] - rows[i]
            f = (Y - rows[i]) / th
    side = 1 if rnd(me, 1, 133) > 0.35 else -1
    n = 9 + floor(5 * rnd(me, 2, 133))
    p = side * x * n + (1 - f) ** 2.1 * th * n * 2.6 + 0.35 * noise(x, y, 0.4, 0.4, 134)
    k = floor(p)
    g = p - k
    a = rnd(k % n, me, 135)
    fine = 0.5 + 0.5 * sin(6.2832 * p * 5)
    return 0.62 * a + 0.2 * fine + 0.18 * g, 1 + me, 0.55 * a + 0.35 * smoothstep(g, 0, 0.3) * smoothstep(g, 1, 0.8) + 0.2 * smoothstep(f, 0, 0.05) - 0.3 * smoothstep(f, 0.05, 0)
s    = beds()
r    = tile_random(s.id, seed=137).value
d    = fine_detail(size=0.02, specks=0.45, pits=0.45, seed=138)
crk  = fractures(mode="lines", count=2, angle=80, strands=1, width=0.003, wiggle=0.4, branches=0.3, seed=139).depth
st   = mix(ramp(s.lam, ["#b97848", "#d39c66", "#e6c594", "#c98458"]), ramp(s.lam, ["#a65c44", "#c98a68", "#e0b890", "#b46e52"]), r) * (0.58 + 0.85 * d.tone)
st   = mix(st, "#57463b", fbm(freq=6, octaves=8, gain=0.7, seed=140).smoothstep(0.6, 0.72) * 0.45)
material(relief=0.03, tile_size=3, base=surface(albedo=mix(st, "#4a3527", crk * 0.7), roughness=0.94, height=0.3 + relief_ * 0.9 * s.h - 0.2 * crk + 0.08 * d.height))
