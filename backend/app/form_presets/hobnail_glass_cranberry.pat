# Hobnail glass, 14 cm across: rows of round raised knobs with milky opal tips on deep pink glass, soft moulded dips
opal = 0.6         # milky opalescence of the tips
depth = 0.5        # depth of the relief
@helper
def hexa(x, y, n, m):
    best, hu, hv, hx, hy = 9, 0, 0, 0, 0
    for k in range(3):
        j = floor(y * m) + k - 1
        s = x * n - 0.5 * (j % 2)
        px, py = s - floor(s) - 0.5, (y * m - j - 0.5) * 0.866
        if hypot(px, py) < best:
            best, hu, hv, hx, hy = hypot(px, py), floor(s) % n, j % m, px, py
    return 0.5 - max(abs(hx), abs(hx) * 0.5 + abs(hy) * 0.866), hx, hy, hu, hv
@pixel(units=1, out="knob sad")
def nails(x, y):
    e, hx, hy, u, v = hexa(x, y, 9, 10)
    d = hypot(hx, hy)
    k = max(1 - (d / 0.4) ** 2, 0)
    return k ** 0.7, smoothstep(d, 0.38, 0.56)
p    = nails()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=676)
material(relief=0.05, tile_size=0.14, base=surface(albedo=mix(mix("#a81f4c", "#d6517a", 0.5 * soft + 0.6 * p.sad), "#f0dfe2", p.knob.smoothstep(0.35, 1) * opal),
    roughness=0.05 + 0.04 * soft, height=(0.12 + 0.78 * p.knob + 0.05 * p.sad + 0.02 * soft) * (0.4 + 1.2 * depth)))
