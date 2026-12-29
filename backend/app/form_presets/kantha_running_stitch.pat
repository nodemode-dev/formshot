# Kantha, running stitch, 40 cm across: soft old cotton covered in rows of running stitch, a lotus wheel and leaves filled in red, green and blue
pucker = 0.6   # ripples the stitches pull
washed = 0.12   # softened by washing
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def leaf(px, py, a, l, w):                   # pointed leaf from 0, 0 along angle a: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    return 4 * w * u * (1 - u) - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@pixel(units=80, out="color on up")
def drawn(x, y):
    j = floor(y)
    f = y - j - 0.5
    i = floor(x / 2 + 0.5 * (j % 2))
    g = x / 2 + 0.5 * (j % 2) - i - 0.5
    X, Y = (2 * i + 1 - (j % 2)) / 80 * 2, (j + 0.5) / 80 * 2
    c = "#f0ebdf"
    for k in range(2):
        px, py = near(X - 0.5 - k, 2), near(Y - 0.5 - k, 2)
        r, a = hypot(px, py), atan2(py, px)
        q = bloom(px, py, 0.45, 8, 0.35, 0)
        if q > 0:
            c = "#b5323a"
        if q > 0.09:
            c = "#e2a83e"
        if r < 0.17:
            c = "#2f5a8a"
        if r < 0.08:
            c = "#b5323a"
        px, py = near(X - 1.5 - k, 2), near(Y - 0.5 - k, 2)
        for A in (0.7854, 2.3562, 3.927, 5.4978):
            d, v = leaf(px, py, A, 0.5, 0.1)
            if d > 0:
                c = "#3f7a5a"
            if d > 0.0 and abs(v) < 0.03:
                c = "#e2a83e"
        if hypot(px, py) < 0.09:
            c = "#b5323a"
    w = 0.4 + 0.05 * (rnd(i % 40, j, 721) - 0.5)
    f += 0.12 * (rnd(i % 40, j, 722) - 0.5) + 0.16 * g * (rnd(i % 40, j, 723) - 0.5) * 2
    d = min(w - abs(g), 0.42 - abs(f))
    on = smoothstep(d, -0.03, 0.08)
    up = on * sqrt(max(1 - (f / 0.44) ** 2, 0)) * (0.6 + 0.4 * cos(3.6 * g))
    return c, on, up
p    = drawn()
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=716)
yarn = 0.5 * aniso_noise(scale=(180, 40), octaves=3, gain=0.75, seed=717) + 0.5 * aniso_noise(scale=(40, 180), octaves=3, gain=0.75, seed=718)
soft = fbm(freq=30, octaves=5, gain=0.62, seed=719)
hang = fbm(freq=4, octaves=4, gain=0.45, seed=720)
cloth = mix("#d9cdb6", "#ebe3d0", soft) * (0.72 + 0.26 * yarn + 0.12 * fuzz)
silk_ = mix(p.color, "#dcd5c6", washed * (0.15 + 0.4 * soft)) * (0.62 + 0.4 * p.up + 0.14 * fuzz)
pull = p.on.blur(0.006)
material(relief=0.0055, tile_size=0.4, base=surface(albedo=mix(cloth, silk_, p.on), roughness=0.92 - 0.22 * p.on * p.up, height=0.4 * hang + pucker * (0.4 * soft - 0.55 * pull) + 0.4 * p.up + 0.05 * yarn))
