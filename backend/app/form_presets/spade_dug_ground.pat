# Freshly dug ground, 1.5 m across: garden soil turned by the spade, tilted square clods with smooth sliced sides and crumbling tops
@pixel(units=6, out="edge id u v")
def clod(x, y):
    X = x + 0.07 * fbm(x, y, 0.3, 0.3, 308, 4)
    Y = y + 0.07 * fbm(x, y, 0.3, 0.3, 309, 4)
    f1, f2, me, uu, vv = 9, 9, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(X) + i, floor(Y) + j
            a, b = gx % 6, gy % 6
            dx = X - gx - 0.5 - 0.75 * (rnd(a, b, 301) - 0.5)
            dy = Y - gy - 0.5 - 0.75 * (rnd(a, b, 302) - 0.5)
            d = hypot(dx, 1.0 * dy)
            if d < f1:
                t = 6.283 * rnd(a, b, 303)
                f2, f1, me = f1, d, 1 + a + b * 6
                uu, vv = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            elif d < f2:
                f2 = d
    return f2 - f1, me, uu, vv
g    = clod()
raw  = 0.55        # how high the clods stand
@pixel(units=6, out="h cut")
def slab(x, y):
    k = g.id
    tx, ty = 1.5 * (rnd(k, 1, 303) - 0.5), 0.5 + 0.9 * rnd(k, 2, 303)
    top = 0.5 + tx * g.u + ty * g.v + 0.25 * rnd(k, 3, 303)
    side = 0.95 - 1.3 * g.v
    e = smoothstep(g.edge, 0, 0.16)
    return min(top, side) * e, smoothstep(side - top, 0.02, -0.05) * e
s    = slab()
r    = tile_random(g.id, seed=304).value
cr   = rocks(density=1 - 0.8 * s.cut, size=0.03, smallest=0.005, large=0.25, amount=1, chunky=0.7, rough=1, rounding=0.5, seed=305)
d    = fine_detail(id=g.id, size=0.035, specks=0.35, pits=0.5, seed=306)
wrm  = scratches(count=70, length=(0.02, 0.07), width=0.0035, angle_spread=180, curve=0.8, profile="round", seed=307).smoothstep(0.3, 0.6)
soil = palette(id=g.id, colors=[(0, "#4c3a2b"), (0.5, "#5f4a37"), (0.8, "#735b44"), (1, "#3e2f23")], size=0.1, seed=308) * (0.5 + d.tone) * (0.9 + 0.25 * r)
col  = mix(mix(soil, soil * 0.8, s.cut), "#b7a27c", wrm * 0.7)
h    = raw * 1.1 * s.h + 0.2 * cr.height * (1 - 0.85 * s.cut) + 0.05 * d.height
material(relief=0.1, tile_size=1.5, base=surface(albedo=col, roughness=0.95 - 0.45 * s.cut, height=h))
