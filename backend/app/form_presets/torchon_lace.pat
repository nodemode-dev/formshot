# Torchon bobbin lace, 8 cm across: plaited net on the diagonal with solid diamonds and eight-legged spiders by turns, ivory linen thread
fluff = 0.3        # soft fibres round the threads
@helper
def cord(d, r):
    return sqrt(max(1 - (d / r) ** 2, 0))
@pixel(units=32, out="height side id twist")
def lace_(x, y):
    p, q = (x + y) / 2, (x - y) / 2
    n, m = floor((x + y) / 16), floor((x - y) / 16)
    u, v = x + y - 16 * n - 8, x - y - 16 * m - 8
    kind = (n + m) % 2
    a, b = (x + y) / 2, (x - y) / 2
    da, db = abs(a - floor(a) - 0.5), abs(b - floor(b) - 0.5)
    e = 8 - max(abs(u), abs(v))
    t, side, me, tw = 0, 0, 1 + floor(a) % 32, x
    if e < 2.1:
        t = max(0.62 * cord(da, 0.19), 0.7 * cord(db, 0.19))
        side = db < da
        t = max(t, 0.75 * cord(hypot(da, db), 0.3))
    elif kind == 0:
        c, d = x * 2 - floor(x * 2) - 0.5, y * 2 - floor(y * 2) - 0.5
        up = (floor(x * 2) + floor(y * 2)) % 2
        t = max(cord(c, 0.42) * (0.62 + 0.3 * up), cord(d, 0.42) * (0.92 - 0.3 * up))
        side = cord(d, 0.42) * (0.92 - 0.3 * up) > cord(c, 0.42) * (0.62 + 0.3 * up)
        me = 40 + floor(x * 2) % 64
        t = max(t, 0.4)
        if e < 2.6:
            t = max(t, 0.95)
    else:
        r = hypot(u, v) / 1.4142
        for k in range(4):
            o = 1.4 * k - 2.1
            sq = 1 - 0.85 * smoothstep(r, 4.6, 1.2)
            t = max(t, 0.6 * cord(u - o * 2 * sq, 0.42))
            t = max(t, 0.62 * cord(v - o * 2 * sq, 0.42))
        if r < 1.9:
            c = r * 2.4 - floor(r * 2.4) - 0.5
            t = 0.75 + 0.25 * cord(c, 0.5)
    return t, side, me, 0.5 + 0.5 * sin(6.2832 * 2 * (x + y * 0.5))
w    = lace_()
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=14)
fib  = mix(aniso_noise(scale=(180, 40), octaves=2, gain=0.7, seed=796), aniso_noise(scale=(40, 180), octaves=3, gain=0.8, seed=111), w.side)
r    = tile_random(w.id, seed=687).value
on   = (w.height + 0.05 * fluff * (fuzz - 0.5)).smoothstep(0.03, 0.09)
yarn = mix("#a89c82", "#f1ebda", (0.02 + 0.55 * w.height + 0.32 * fib + 0.16 * w.twist + 0.08 * r).clamp()) * (0.9 + 0.2 * fuzz)
under = "#3a3633"
body = mix(under, yarn, on)

material(relief=0.0055, tile_size=0.08, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.9 * w.height + 0.05 * fib + 0.08 * fluff * fuzz) * on, opacity=on))
