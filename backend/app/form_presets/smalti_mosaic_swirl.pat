# Smalti mosaic, 50 cm across: small thick chips of glass paste set in curving rows that turn round spirals, cobalt, turquoise and gold, uneven glinting faces
grout_ = 0.4       # width of the joints
@pixel(units=2, out="d id lay z")
def rows(x, y):
    i, j = floor(x), floor(y)
    a, b = i % 2, j % 2
    s = (a + b) % 2
    px, py = x - i - 0.5, y - j - 0.5
    r, t = hypot(px, py), atan2(py, px) / 6.2832
    m = max(abs(px), abs(py))
    n = 15
    q = r * 2 * n
    if r > 0.46:
        q = 13.8 + (hypot(0.5 - abs(px), 0.5 - abs(py))) * 26
        qx, qy = 0.5 - abs(px), 0.5 - abs(py)
        t = atan2(qy, qx) / 6.2832 * (1 - 2 * (px * py > 0)) * 1.0 + 0.25 * (px > 0) + 0.5 * (py > 0)
        r = hypot(qx, qy)
        k = floor(r * 30)
        f = r * 30 - k
        cnt = max(round(6.2832 * (k + 0.5) / 30 * 26 / 4), 1) * 4
        g = t * cnt
        e = min(min(f, 1 - f) / 30, abs(g - floor(g) - 0.5) * -1 / 26 + 0.5 / 26)
        e = min(e, (hypot(px, py) - 0.46) * 0.9)
        return e, 1 + k + 40 * (floor(g) % 200) + 9000, 0.9 - 0.02 * k, 0
    k = floor(q)
    f = q - k
    cnt = max(round(6.2832 * (k + 0.5) / 2 / n * 26), 3)
    g = (t + 0.13 * k) * cnt
    e = min(min(f, 1 - f) / 2 / n, (0.5 - abs(g - floor(g) - 0.5)) / 26)
    e = min(e, (0.46 - r) * 0.9)
    arm = t * 3 + k * 0.075 * (1 - 2 * s)
    c = arm - floor(arm)
    return e, 1 + k + 40 * (floor(g) % cnt) + 4000 * (a + 2 * b), floor(c * 3) / 3 * 0.6 + 0.0, 1
s    = rows()
r, w, v = tile_random(s.id, seed=2051).value, tile_random(s.id, seed=2052).value, tile_random(s.id, seed=2053).value
fine = fbm(freq=60, octaves=4, gain=0.8, seed=2054)
on   = (s.d + 0.002 * (fine - 0.5) - 0.0008 - 0.0035 * grout_).smoothstep(0, 0.0015)
hue  = ramp(s.lay, [(0, "#24489a"), (0.1, "#2f9aa8"), (0.3, "#d8b04c"), (0.5, "#c0402f"), (0.7, "#e6dfc8")], interpolation="constant")
hue  = mix(hue, ramp(v, [(0, "#1f2f6a"), (0.5, "#5fc0b8"), (1, "#efe0a8")]), 0.22) * (0.72 + 0.5 * r)
dome = (s.d * 60).clamp(0, 1).pow(0.4)
material(relief=0.016, tile_size=0.5, base=surface(albedo=mix(mix("#a89c88", "#c4b8a2", fine), hue, on), roughness=mix(0.92, 0.1 + 0.2 * w, on), height=mix(0.2 + 0.05 * fine, 0.45 + 0.35 * r + 0.2 * dome + 0.1 * (warp(fine, amount=0.01, freq=10) - 0.5), on)))
