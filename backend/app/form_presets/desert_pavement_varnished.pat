# Desert pavement, 80 cm across: closely fitted flat stones with dark shiny desert varnish over pale dust, reg or gibber plain
@pixel(units=16, out="edge id u v")
def fit(x, y):
    X = x + 0.06 * fbm(x, y, 0.3, 0.3, 58, 4)
    Y = y + 0.06 * fbm(x, y, 0.3, 0.3, 59, 4)
    f1, f2, me, uu, vv = 9, 9, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(X) + i, floor(Y) + j
            a, b = gx % 16, gy % 16
            dx = X - gx - 0.5 - 0.85 * (rnd(a, b, 51) - 0.5)
            dy = Y - gy - 0.5 - 0.85 * (rnd(a, b, 52) - 0.5)
            d = hypot(dx, 1.0 * dy)
            if d < f1:
                t = 6.283 * rnd(a, b, 53)
                f2, f1, me = f1, d, 1 + a + b * 16
                uu, vv = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            elif d < f2:
                f2 = d
    return f2 - f1, me, uu, vv
g    = fit()
varnish = 0.6      # dark shiny coat on the stones
r, k = tile_random(g.id, seed=61).value, tile_random(g.id, seed=62).value
sm   = rocks(size=0.014, smallest=0.003, large=0.3, amount=0.85, chunky=0.4, rough=0.3, rounding=0.3, seed=63)
q    = tile_random(sm.id, seed=64).value
d    = fine_detail(id=g.id, size=0.025, specks=0.4, pits=0.35, seed=65)
gap  = 0.1 + 0.16 * k
face = (g.edge - gap).smoothstep(0, 0.09) * (r - 0.1).smoothstep(0, 0.02)
raw  = ramp(k, ["#a07f63", "#b59a7c", "#8d7a6c", "#9a6a52"])
var_ = mix("#3d2f2a", "#5a4238", d.tint)
coat = (varnish + 0.5 * (r - 0.5) - 0.25 + 0.4 * (d.tone - 0.5)).smoothstep(0, 0.3)
st   = mix(raw, var_, coat) * (0.6 + 0.8 * d.tone)
dust = mix("#c9ae8a", "#dcc5a4", fbm(freq=110, octaves=4, gain=0.9, seed=66)) * (0.75 + 0.25 * q)
tilt = (g.u * (r - 0.5) + g.v * (k - 0.5)) * 0.9
h    = mix(0.1 + 0.25 * sm.height, 0.5 + 0.18 * r + tilt + 0.1 * d.height, face)
material(relief=0.026, tile_size=0.8, base=surface(albedo=mix(dust, st, face), roughness=mix(0.95, 0.62 - 0.36 * coat, face), height=h))
