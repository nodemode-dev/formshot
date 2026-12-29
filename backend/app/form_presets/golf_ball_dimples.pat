# Golf ball, 4 cm across: white hard shell packed with round dimples of two sizes, clear coat, a scuff and grass stain
stain = 0.3        # grass stain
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
@pixel(units=1, out="dim rim")
def dimples(x, y):
    e, hx, hy, u, v = hexa(x, y, 7, 8)
    d = hypot(hx, hy)
    r = 0.43 if (u + 2 * v) % 3 > 0.5 else 0.37
    return smoothstep(d, r, r - 0.16) * (1 - 0.25 * (d / r) ** 2), smoothstep(abs(d - r - 0.015), 0.035, 0)
p    = dimples()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=132)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=141)
scr  = scratches(count=50, length=(0.03, 0.2), width=0.002, angle=30, angle_spread=30, breakup=0.4, seed=149)
gs   = (0.7 * soft + 0.4 * fine - 0.72 + 0.35 * stain).smoothstep(0, 0.2)
material(relief=0.035, tile_size=0.04, base=surface(albedo=mix(mix("#d8dad8", "#f0f0ee", 0.75 - 0.4 * p.dim + 0.25 * soft), "#8da061", gs * 0.4) * (1 - 0.12 * scr),
    roughness=0.14 + 0.12 * soft + 0.3 * max(gs, scr), height=(0.75 - 0.42 * p.dim + 0.05 * p.rim - 0.03 * scr) * (0.4 + 1.2 * depth)))
