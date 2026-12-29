# Cut and loop carpet, 50 cm across: velvety cut waves beside rows of tight loops, tone in tone hotel carpet in teal
sheen = 0.5        # brightness of the cut parts
@pixel(units=64, out="height id cut")
def tufts(x, y):
    w = sin(6.2832 * (x / 32) + 1.4 * sin(6.2832 * y / 64)) + 0.9 * sin(6.2832 * (y / 21.3333) + 1.2 * sin(6.2832 * x / 64))
    c = smoothstep(w, -0.08, 0.12)
    best, me = 0, 0
    for m in range(3):
        i = floor(x) + m - 1
        o = 0.5 * (i % 2)
        j = floor(y - o)
        a, b = x - i - 0.5, y - o - j - 0.5
        q = (a / 0.56) ** 2 + (b / 0.62) ** 2
        if q < 1 and sqrt(1 - q) > best:
            best, me = sqrt(1 - q), 1 + i % 64 + 64 * (j % 64)
    return best, me, c
t    = tufts()
r    = tile_random(t.id, seed=221).value
fuzz = fbm(freq=150, octaves=5, gain=1.0, seed=222)
nap  = fbm(freq=60, octaves=5, gain=0.9, seed=223)
loop = mix("#1d4a50", "#4d8488", (0.6 * t.height + 0.2 * r + 0.25 * fuzz).clamp()) * (0.45 + 0.55 * t.height)
cut  = mix("#2f6f74", "#7db5b3", (0.45 * nap + 0.45 * fuzz + 0.1 * sheen + 0.1 * r).clamp()) * (0.8 + 0.3 * sheen)
soft = t.cut.blur(0.004)
material(relief=0.018, tile_size=0.5, base=surface(albedo=mix(loop, cut, t.cut), roughness=0.95 - 0.08 * t.cut, height=mix(0.4 * t.height, 0.72 + 0.14 * nap + 0.12 * fuzz, soft)))
