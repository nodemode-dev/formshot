# Needle ice in soil, 20 cm across: bundles of clear ice threads that lift crumbs of earth on a frosty night
@pixel(units=4, out="edge id u v")
def tuft(x, y):
    X = x + 0.2 * fbm(x, y, 0.35, 0.35, 158, 4)
    Y = y + 0.2 * fbm(x, y, 0.35, 0.35, 159, 4)
    f1, f2, me, uu, vv = 9, 9, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(X) + i, floor(Y) + j
            a, b = gx % 4, gy % 4
            dx = X - gx - 0.5 - 0.8 * (rnd(a, b, 151) - 0.5)
            dy = Y - gy - 0.5 - 0.8 * (rnd(a, b, 152) - 0.5)
            d = hypot(dx, 1.0 * dy)
            if d < f1:
                t = 6.283 * rnd(a, b, 153)
                f2, f1, me = f1, d, 1 + a + b * 4
                uu, vv = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            elif d < f2:
                f2 = d
    return f2 - f1, me, uu, vv
lift = 0.6         # how much ice stands free of the soil
t    = tuft()
@pixel(units=4, out="ice end")
def threads(x, y):
    u, v = t.u, t.v
    b = 0.28 * v * v
    s = noise(u + b + 9 * rnd(t.id, 1, 153), v, 0.035, 0.8, 154) + 0.6 * noise(u + b, v, 0.016, 0.5, 155)
    e = smoothstep(0.38 + 0.22 * noise(u, 0.3, 0.07, 5, 156) - abs(v), 0, 0.1)
    return 0.5 + 0.5 * s, e
n    = threads()
c    = rocks(size=0.055, smallest=0.006, large=0.2, amount=1, chunky=0.7, rough=0.9, rounding=0.6, seed=157)
d    = fine_detail(id=c.id, size=0.02, specks=0.3, pits=0.5, seed=158)
r    = tile_random(t.id, seed=159).value
capp = (fbm(freq=14, octaves=6, gain=0.65, seed=160) + 0.25 * r - 0.42 - 0.3 * lift).smoothstep(0, 0.06)
ice  = n.end * (1 - capp)
soil = palette(id=c.id, colors=[(0, "#4d3c2d"), (0.5, "#614c39"), (1, "#3b2d22")], size=0.05, seed=161) * (0.5 + d.tone)
frost = ramp(n.ice, [(0.2, "#7f939b"), (0.5, "#b9c9cd"), (0.8, "#e9eeee")])
h    = mix(0.3 * c.height, 0.42 + 0.2 * r + 0.32 * n.ice, ice)
h    = mix(h, 0.75 + 0.35 * c.height, capp * n.end)
material(relief=0.1, tile_size=0.2, base=surface(albedo=mix(soil, frost, ice), roughness=mix(0.95, 0.2, ice), height=h + 0.03 * d.height))
