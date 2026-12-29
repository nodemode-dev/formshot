# Reticella needle lace, 12 cm across: square windows filled with wheels, pointed stars and rings in buttonhole stitch, Renaissance collar work in ivory linen
fluff = 0.3        # soft fibres round the threads
@helper
def cord(d, r):
    return sqrt(max(1 - (d / r) ** 2, 0))
@pixel(units=4, out="height side id twist")
def lace_(x, y):
    n, m = floor(x), floor(y)
    px, py = x - n - 0.5, y - m - 0.5
    r, a = hypot(px, py), atan2(py, px)
    e = 0.5 - max(abs(px), abs(py))
    t = 0.95 * cord(e, 0.055)
    tw = (px + py) * 14
    k = (n + m) % 2
    s = 8 - 0 * k
    f = a / 6.2832 * s
    f = (f - floor(f + 0.5)) * 6.2832 / s
    sp = r * abs(sin(f))
    if e > 0.05:
        z = 0.6 * cord(sp, 0.016)
        z = max(z, 0.85 * cord(r - 0.13, 0.028))
        if k == 0:
            z = max(z, 0.8 * cord(r - 0.35, 0.026))
            lim = 0.04 * (r - 0.13) / 0.1
            if r > 0.13 and r < 0.35:
                q = abs(f) * r
                if q < (0.35 - r) * 0.36:
                    z = max(z, 0.62 + 0.16 * cos(r * 160))
            z = max(z, 0.75 * cord(hypot(r - 0.4, abs(f) * r), 0.028))
        else:
            q = abs(f) * r
            if r > 0.15 and q < 0.055 * sqrt(max(1 - ((r - 0.29) / 0.14) ** 2, 0)):
                z = max(z, 0.6 + 0.18 * cos(r * 160))
            z = max(z, 0.7 * cord(abs(px) + abs(py) - 0.46, 0.028))
        if r < 0.05:
            z = 0.9
        t = max(t, z)
    return t, 0, 1 + n + 5 * m, 0.5 + 0.5 * sin(6.2832 * (tw + r * 12))
w    = lace_()
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=422)
fib  = mix(aniso_noise(scale=(180, 40), octaves=2, gain=0.7, seed=101), aniso_noise(scale=(40, 180), octaves=3, gain=0.8, seed=25), w.side)
r    = tile_random(w.id, seed=786).value
on   = (w.height + 0.05 * fluff * (fuzz - 0.5)).smoothstep(0.03, 0.09)
yarn = mix("#ab9d80", "#f0e8d4", (0.02 + 0.55 * w.height + 0.32 * fib + 0.16 * w.twist + 0.08 * r).clamp()) * (0.9 + 0.2 * fuzz)
under = "#3a3633"
body = mix(under, yarn, on)

material(relief=0.006, tile_size=0.12, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.9 * w.height + 0.05 * fib + 0.08 * fluff * fuzz) * on, opacity=on))
