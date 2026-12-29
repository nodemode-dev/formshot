# Gold granulation, 2 cm across: ancient goldwork, tiny balls soldered in triangles and lines on a soft sheet, red-brown earth between
earth = 0.35       # burial dirt left between the grains
@pixel(units=6, out="height ball id")
def form(x, y):
    q = 1 / 6
    h = q * 0.866
    n = floor(y / 6 * 42)
    hh = 6 / 42
    best, b, me = 0, 0, 0
    for k in range(3):
        j = floor(y / hh) + k - 1
        o = 0.5 * (abs(j) % 2)
        i0 = floor(x / q - o)
        for m in range(3):
            i = i0 + m - 1
            cx, cy = (i + o + 0.5) * q, (j + 0.5) * hh
            row = j % 14
            px = (cx + 1 * floor((j % 42) / 14)) % 2
            tri = abs(px - 1) * 6
            on = 0
            if row < 7 and tri < 6.4 - row * 0.5 - (6 - row) * 0.45 - 2.4 + row * 0.45 + 0.01:
                on = 1
            if row == 9 or row == 13:
                on = 1
            if row > 9 and row < 13 and (i % 4 < 1):
                on = 1
            if on == 1:
                r = hypot(x - cx, y - cy) / (q * 0.52 * (0.86 + 0.14 * rnd(i % 36, j % 42, 394)))
                if r < 1:
                    z = 0.25 + 0.75 * sqrt(1 - r * r)
                    if z > best:
                        best, b, me = z, 1, 1 + i % 36 + 36 * (j % 42)
    return best, b, me
m    = form()
r    = tile_random(m.id, seed=401).value
bed  = fbm(freq=7, octaves=6, gain=0.55, seed=408)
fine = fbm(freq=80, octaves=4, gain=0.8, seed=415)
low  = ((1 - m.height) * 0.6 + bed - 0.95 + 0.4 * earth).smoothstep(0, 0.1) * cavity(m.height, radius=0.01, strength=8).smoothstep(1, 0.75)
dirt = low.threshold(0.5)
material(relief=0.035, tile_size=0.02, base=surface(albedo=mix(mix("#dba94e", "#f5d992", 0.4 * r * m.ball + 0.3 * fine + 0.35 * m.height), "#7c4a30", dirt), metallic=1 - dirt, roughness=mix(0.2 + 0.12 * fine + 0.06 * r, 0.8, dirt), height=m.height + 0.12 * bed + 0.01 * fine))
