# Liesegang rings, 80 cm across: nested rusty rings of iron in pale sandstone, each joint block with its own set of bands
@pixel(units=3, out="edge id u v")
def blk(x, y):
    X = x + 0.05 * fbm(x, y, 0.6, 0.6, 268, 4)
    Y = y + 0.05 * fbm(x, y, 0.6, 0.6, 269, 4)
    f1, f2, me, uu, vv = 9, 9, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(X) + i, floor(Y) + j
            a, b = gx % 3, gy % 3
            dx = X - gx - 0.5 - 0.8 * (rnd(a, b, 261) - 0.5)
            dy = Y - gy - 0.5 - 0.8 * (rnd(a, b, 262) - 0.5)
            d = hypot(dx, 1.0 * dy)
            if d < f1:
                t = 6.283 * rnd(a, b, 263)
                f2, f1, me = f1, d, 1 + a + b * 3
                uu, vv = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            elif d < f2:
                f2 = d
    return f2 - f1, me, uu, vv
iron = 0.6         # strength of the rings
b_   = blk()
r, k = tile_random(b_.id, seed=262).value, tile_random(b_.id, seed=263).value
wob  = fbm(freq=5, octaves=5, gain=0.5, seed=264)
@pixel(units=3, out="ring big")
def bands(x, y):
    e = b_.edge + 0.32 * (wob - 0.5) + 0.12 * b_.u * (r - 0.5)
    p = (max(e, 0) + 0.02) ** 0.7 * (9 + 5 * k)
    m = floor(p)
    f = p - m
    a = rnd(m + 31 * b_.id, 1, 265)
    return smoothstep(f, 0, 0.18) * smoothstep(f, 0.3 + 0.5 * a, 0.2 + 0.4 * a) * (0.4 + 0.6 * a), rnd(m + 31 * b_.id, 2, 265)
s    = bands()
gap  = (0.035 - b_.edge).smoothstep(0, 0.025)
d    = fine_detail(size=0.02, specks=0.6, pits=0.4, seed=266)
lam  = aniso_noise(scale=(3, 60), octaves=4, gain=0.6, seed=267)
st   = mix(ramp(s.big, ["#d9c19a", "#cfa877", "#e2d2b4"]), ramp(s.big, ["#8f4a26", "#a8602e", "#74381f"]), s.ring * (0.35 + iron * 0.65)) * (0.56 + 0.7 * d.tone + 0.16 * lam)
material(relief=0.022, tile_size=0.8, base=surface(albedo=mix(st, "#4a3021", gap * 0.85), roughness=0.92 - 0.08 * s.ring, height=0.5 + 0.12 * r + 0.28 * s.ring * iron + 0.08 * lam - 0.5 * gap + 0.08 * d.height))
