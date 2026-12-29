# Drawn thread work, 12 cm across: linen with bands of threads pulled out, the rest tied into hourglass bundles, square corners and whipped edges
fluff = 0.3        # soft fibres round the threads
@helper
def cord(d, r):
    return sqrt(max(1 - (d / r) ** 2, 0))
@pixel(units=60, out="height side id twist")
def lace_(x, y):
    y = (y + 6.5) % 60
    v = y % 30
    t, side, me, tw = 0, 0, 1 + floor(x), y
    if v < 16:
        i, j = floor(x), floor(y)
        a, b = x - i - 0.5, y - j - 0.5
        up = (i + j) % 2
        t = cord(a, 0.54) * 0.7
        if up == 0:
            t, side, me, tw = cord(b, 0.54) * 0.7, 1, 70 + j, x
        t = max(t, 0.36)
        if v < 1.2 or v > 14.8:
            f = (x * 0.75 + v * 0.4) - floor(x * 0.75 + v * 0.4) - 0.5
            t, me, tw = 0.72 + 0.28 * cord(f, 0.5), 140 + floor(x * 0.75), f
    else:
        s = (v - 23) / 7
        n = floor(x / 6)
        u = x - 6 * n - 3
        pinch = 0.32 + 0.6 * s * s
        q = u / 3 / pinch * 3
        if abs(q) < 3 and abs(q) >= 0:
            i = floor(q)
            t = 0.6 * cord(q - i - 0.5, 0.5) * (0.7 + 0.3 * (1 - abs(q) / 3))
            me = 200 + i + 7 * n
        if abs(s) < 0.13 and abs(u) < 1.35:
            t, side, tw = 0.75 + 0.25 * cord(s, 0.13), 1, v * 3
        elif abs(s) < 0.035:
            t = max(t, 0.5)
    return t, side, me, 0.5 + 0.5 * sin(6.2832 * 2 * tw)
w    = lace_()
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=340)
fib  = mix(aniso_noise(scale=(180, 40), octaves=2, gain=0.7, seed=856), aniso_noise(scale=(40, 180), octaves=3, gain=0.8, seed=449), w.side)
r    = tile_random(w.id, seed=179).value
on   = (w.height + 0.05 * fluff * (fuzz - 0.5)).smoothstep(0.03, 0.09)
yarn = mix("#a5977c", "#e9e0cb", (0.02 + 0.55 * w.height + 0.32 * fib + 0.16 * w.twist + 0.08 * r).clamp()) * (0.9 + 0.2 * fuzz)
under = "#3a3633"
body = mix(under, yarn, on)

material(relief=0.0055, tile_size=0.12, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.9 * w.height + 0.05 * fib + 0.08 * fluff * fuzz) * on, opacity=on))
