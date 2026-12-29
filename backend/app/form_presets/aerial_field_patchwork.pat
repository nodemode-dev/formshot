# Patchwork of fields, 1000 m across: small hedged fields of every shape, ploughed, mown, green and gold, each worked in its own direction
@pixel(units=6, out="edge id u v")
def plot(x, y):
    X = x + 0.02 * fbm(x, y, 0.8, 0.8, 48, 4)
    Y = y + 0.02 * fbm(x, y, 0.8, 0.8, 49, 4)
    f1, f2, me, uu, vv = 9, 9, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(X) + i, floor(Y) + j
            a, b = gx % 6, gy % 6
            dx = X - gx - 0.5 - 0.95 * (rnd(a, b, 41) - 0.5)
            dy = Y - gy - 0.5 - 0.95 * (rnd(a, b, 42) - 0.5)
            d = hypot(dx, 1.25 * dy)
            if d < f1:
                t = 6.283 * rnd(a, b, 43)
                f2, f1, me = f1, d, 1 + a + b * 6
                uu, vv = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            elif d < f2:
                f2 = d
    return f2 - f1, me, uu, vv
hedge = 0.5        # thickness of the hedges
p    = plot()
r, k = tile_random(p.id, seed=51).value, tile_random(p.id, seed=52).value
j    = tile_random(p.id, seed=53).value
@pixel(units=6, out="row tram")
def rows(x, y):
    q = rnd(p.id, 1, 54)
    f = p.u * (14 + 16 * q)
    g = p.u * 5
    return 0.5 + 0.5 * cos(6.28318 * f), smoothstep(abs(abs(g - round(g)) - 0.09), 0.035, 0.015)
s    = rows()
d    = fine_detail(size=0.01, specks=0.5, pits=0.3, seed=55)
soft = fbm(freq=9, octaves=7, gain=0.62, seed=56)
tree_ = scatter(density=(p.edge.smoothstep(0.05 + 0.06, 0.02) * 0.7 * (0.3 + hedge) + 0.006).clamp(), count=9000, size=0.0075, scale=(0.3, 1), rough=0.6, outline="natural", seed=57)
h_   = tree_.height.smoothstep(0.05, 0.2)
q    = tile_random(tree_.id, seed=58).value
fi   = ramp(r, [(0, "#6f8f45"), (0.18, "#8aa654"), (0.32, "#c9b264"), (0.46, "#7c5f45"), (0.58, "#a88a5c"), (0.68, "#5b7d3c"), (0.8, "#b7bb6c"), (0.9, "#d8c23e")], interpolation="constant")
fi   = fi * (0.7 + 0.16 * s.row * (k - 0.2).clamp() * 1.4 + 0.3 * d.tone + 0.22 * soft)
fi   = mix(fi, fi * 0.75, s.tram * (j - 0.5).smoothstep(0, 0.02) * 0.8)
lane = (0.012 - abs(p.edge - 0.012)).smoothstep(0, 0.01) * (1 - h_)
col  = mix(mix(fi, "#cbbd9c", lane * 0.5), mix("#33492a", "#5a7038", q) * (0.7 + 0.5 * tree_.height), h_)
material(relief=0.005, tile_size=1000, base=surface(albedo=col, roughness=0.93, height=0.25 + 0.1 * j + 0.1 * s.row * k + 0.55 * tree_.height + 0.06 * d.height))
