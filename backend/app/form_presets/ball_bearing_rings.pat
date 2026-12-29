# Ball bearings, 16 cm across: deep-groove bearings side by side, polished rings, a crown of balls in a pressed cage, brown grease
grease = 0.4       # grease round the balls
@pixel(units=3, out="height id kind r")
def form(x, y):
    i, j = floor(x), floor(y)
    c = i + 3 * j
    a, b = x - i - 0.5, y - j - 0.5
    r, t = hypot(a, b), atan2(b, a) / 6.2832 + rnd(c, 1, 572)
    z, k = 0, 0
    if r < 0.487:
        if r > 0.385:
            z, k = 0.72 + 0.14 * smoothstep(min(0.487 - r, r - 0.385), 0, 0.02), 1
        elif r > 0.255:
            n = 9
            f = (fract(t * n) - 0.5) * r * 6.2832 / n
            d = hypot(f, r - 0.32)
            z, k = 0.3 + 0.08 * smoothstep(abs(r - 0.32), 0.03, 0.02), 2
            if d < 0.072:
                z, k = 0.42 + 0.38 * sqrt(1 - (d / 0.073) ** 2), 3
            elif d < 0.084:
                z = 0.46
        elif r > 0.155:
            z, k = 0.72 + 0.14 * smoothstep(min(0.255 - r, r - 0.155), 0, 0.02), 1
    return z, 1 + c, k, r
m    = form()
def is_(n):
    return (0.5 - abs(m.kind - n)).threshold(0)
turn = 0.5 + 0.5 * sin(m.r * 420)
fine = fbm(freq=90, octaves=3, gain=0.85, seed=579)
soft = fbm(freq=9, octaves=7, gain=0.67, seed=586)
on   = m.height.threshold(0.05)
muck = (is_(2) * (soft - 0.65 + 0.6 * grease).smoothstep(0, 0.1)).threshold(0.5)
steel = mix("#b5b8bb", "#e8e9ea", 0.35 * turn * is_(1) + 0.35 * fine + 0.3 * soft)
cage = mix("#b39455", "#dcc188", fine)
material(relief=0.075, tile_size=0.16, base=surface(albedo=mix(mix("#42464a", "#5a5f63", fine), mix(mix(steel, cage, is_(2)), "#6a4c2c", muck), on), metallic=on * (1 - muck), roughness=mix(0.6, mix(0.12 + 0.12 * turn * is_(1) + 0.06 * fine, 0.35, muck), on), height=m.height + 0.04 * muck))
