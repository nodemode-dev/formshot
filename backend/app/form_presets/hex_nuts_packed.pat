# Hexagon nuts, 10 cm across: steel nuts packed edge to edge like honeycomb, chamfered faces and threaded holes, black oil in the bores
oil = 0.5          # oil and dirt in the bores
@pixel(units=7, out="height id in_ th")
def form(x, y):
    q = 7 / 8
    best, me, bore, th = 9, 0, 0, 0
    bx, by, bc = 0, 0, 0
    for k in range(3):
        j = floor(y / q) + k - 1
        o = 0.5 * (abs(j) % 2)
        i = round(x - o)
        a, b = x - o - i, y - (j + 0.5) * q
        h = max(abs(a), abs(a) * 0.5 + abs(b) * 0.866 * 0.99)
        if h < best:
            best, bx, by, bc = h, a, b, (i + 7) % 7 + 7 * ((j + 16) % 16 % 8)
    r, t = hypot(bx, by), atan2(by, bx) / 6.2832
    z = smoothstep(best, 0.485, 0.47) * (0.75 + 0.1 * rnd(bc, 1, 229))
    z -= 0.4 * max(r - 0.44, 0)
    z -= 0.1 * smoothstep(r, 0.42, 0.52)
    if r < 0.27:
        f = abs(2 * fract((0.27 - r) * 14 + t) - 1)
        z = z * (0.1 + 0.85 * smoothstep(r, 0.17, 0.27)) + 0.06 * f * smoothstep(r, 0.15, 0.2)
        th = f
        bore = 1
    return z, 1 + bc, bore, th
m    = form()
r    = tile_random(m.id, seed=236).value
fine = fbm(freq=100, octaves=3, gain=0.9, seed=243)
soft = fbm(freq=7, octaves=8, gain=0.68, seed=250)
deep = (0.45 - m.height).smoothstep(0, 0.35)
blk  = (deep * 1.2 + 0.4 * soft - 0.75 + 0.4 * oil).smoothstep(0, 0.2)
on   = 1 - blk.threshold(0.5)
material(relief=0.11, tile_size=0.1, base=surface(albedo=mix("#26231f", mix(mix("#a5a8ab", "#dcdedf", 0.55 * r + 0.3 * fine + 0.2 * soft), "#8a857c", deep * 0.6), on), metallic=on, roughness=mix(0.35, 0.2 + 0.14 * fine + 0.12 * r + 0.15 * deep, on), height=m.height))
