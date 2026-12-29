# Upthrust salt slabs, 6 m across: thick salt plates buckled and pushed over each other, broken rims standing on edge, saw-tooth pan
@pixel(units=4, out="edge id u v")
def plate(x, y):
    X = x + 0.1 * fbm(x, y, 0.4, 0.4, 28, 4)
    Y = y + 0.1 * fbm(x, y, 0.4, 0.4, 29, 4)
    f1, f2, me, uu, vv = 9, 9, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(X) + i, floor(Y) + j
            a, b = gx % 4, gy % 4
            dx = X - gx - 0.5 - 0.75 * (rnd(a, b, 21) - 0.5)
            dy = Y - gy - 0.5 - 0.75 * (rnd(a, b, 22) - 0.5)
            d = hypot(dx, 1.0 * dy)
            if d < f1:
                t = 6.283 * rnd(a, b, 23)
                f2, f1, me = f1, d, 1 + a + b * 4
                uu, vv = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            elif d < f2:
                f2 = d
    return f2 - f1, me, uu, vv
@pixel(units=14, out="edge id u v")
def shard(x, y):
    X = x + 0.08 * fbm(x, y, 0.3, 0.3, 48, 4)
    Y = y + 0.08 * fbm(x, y, 0.3, 0.3, 49, 4)
    f1, f2, me, su, sv = 9, 9, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(X) + i, floor(Y) + j
            a, b = gx % 14, gy % 14
            dx = X - gx - 0.5 - 0.8 * (rnd(a, b, 41) - 0.5)
            dy = Y - gy - 0.5 - 0.8 * (rnd(a, b, 42) - 0.5)
            d = hypot(dx, 1.0 * dy)
            if d < f1:
                t = 6.283 * rnd(a, b, 43)
                f2, f1, me = f1, d, 1 + a + b * 14
                su, sv = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            elif d < f2:
                f2 = d
    return f2 - f1, me, su, sv
g    = plate()
s    = shard()
push = 0.6         # how high the rims stand
r, k = tile_random(g.id, seed=61).value, tile_random(s.id, seed=62).value
k2   = tile_random(s.id, seed=63).value
rim  = (0.3 + 0.2 * r - g.edge).smoothstep(0, 0.1)
tilt = (s.u * (k - 0.5) + s.v * (k2 - 0.5)) * 2.6
lump = fbm(freq=60, octaves=5, gain=0.8, seed=64)
sal  = 0.3 + 0.12 * r + 0.22 * (0.7 - g.edge).smoothstep(0, 0.6).pow(2)
block = 0.45 + 0.35 * k + tilt
cut  = s.edge.smoothstep(0, 0.09)
h    = mix(sal, sal + push * 0.9 * block * cut, rim)
side = rim * (1 - cut)
d    = fine_detail(size=0.02, specks=0.4, pits=0.5, seed=65)
salt = mix("#ddd8cf", "#efede8", 0.5 * lump + 0.5 * d.tone)
dirt = palette(colors=[(0, "#a38c74"), (0.5, "#bba58c"), (1, "#8d7760")], size=0.06, seed=66)
col  = mix(salt, dirt, max(side * 0.85, rim * (k2 - 0.55).smoothstep(0, 0.1) * 0.55))
col  = mix(col, "#d9b9ab", (fbm(freq=4, octaves=6, gain=0.6, seed=67) - 0.5).smoothstep(0, 0.15) * 0.4 * (1 - rim))
material(relief=0.06, tile_size=6, base=surface(albedo=col, roughness=0.8 - 0.2 * lump, height=h + 0.03 * lump + 0.03 * d.height))
