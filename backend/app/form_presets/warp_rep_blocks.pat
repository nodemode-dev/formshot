# Warp rep, 14 cm across: thick and thin wefts hidden under a packed warp, ribs run across and the colours swap in blocks, orange and brown
fluff = 0.2       # soft fibres over the threads
P = [0, 0, 1, 1, 1, 1, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 1, 0, 0, 1, 1, 0, 0, 1, 1, 0, 1, 0, 0, 1, 0, 1, 1, 0, 1, 0, 0, 1, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 1, 1, 1, 1, 0, 0]
pal = ["#c9642c", "#54301f", "#e6cda0"]
@pixel(units=64, out="color height id side twist open")
def cloth(x, y):
    v = y / 2
    i, j = floor(x), floor(v)
    f = v - j
    k = P[floor(j / 2) % 8 * 8 + floor(i / 8)]
    big = f < 0.72
    c = k
    b = (f - 0.36) / 0.38
    if not big:
        c = 1 - c
        b = (f - 0.86) / 0.17
    a = x - i - 0.5
    col = pal[c]
    if i % 32 == 15 or i % 32 == 16:
        col = pal[2]
    t = sqrt(max(1 - b * b, 0)) * (0.35 + 0.65 * big) * (0.8 + 0.2 * sqrt(max(1 - (a / 0.52) ** 2, 0)))
    return col, t, 1 + i + 80 * c, 0, 0.5 + 0.5 * sin(6.2832 * (y + a)), 1
w    = cloth()
fib  = mix(aniso_noise(scale=(320, 30), octaves=3, gain=0.8, seed=711), aniso_noise(scale=(30, 320), octaves=3, gain=0.8, seed=429), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=175)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=584)
r    = tile_random(w.id, seed=86).value
body = w.color * (0.42 + 0.5 * w.height + 0.2 * fib + 0.06 * w.twist + 0.12 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.011, tile_size=0.14, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
