# Whipstitched leather patchwork, 50 cm across: offcuts of tan, rust, olive and grey suede laid edge to edge, thick thongs whipped over the seams
mix_ = 0.7         # difference between the patches
@pixel(units=1, out="e id cord")
def patches(x, y):
    xx, yy = x + 0.02 * noise(x, y, 0.4, 0.4, 2831), y + 0.02 * noise(x, y, 0.4, 0.4, 2832)
    v = yy * 4
    j = floor(v)
    b = v - j
    m = j % 4
    n = 3
    u = xx * n + 0.37 * m + 0.25 * sin(m * 2.1)
    i = floor(u)
    a = u - i
    ex = min(a, 1 - a) / n
    ey = min(b, 1 - b) / 4
    s = xx * 30
    if ex < ey:
        s = yy * 32
    f = abs(s - floor(s) - 0.5) / 31
    d = max(f, 0)
    e = min(ex, ey)
    cord = sqrt(max(1 - (d / 0.0065) ** 2, 0)) * smoothstep(e, 0.021, 0.018) * smoothstep(max(ex, ey), 0.012, 0.02)
    return e, 1 + i % n + 3 * m, cord
p    = patches()
r    = tile_random(p.id, seed=2841).value
gr   = worley(scale=90, bend=0.6, seed=2842).border.smoothstep(0, 0.16)
soft = fbm(freq=4, octaves=7, gain=0.6, seed=2843)
fine = fbm(freq=110, octaves=4, gain=0.85, seed=2844)
nap  = fbm(freq=30, octaves=6, gain=0.75, seed=2846)
hue  = ramp(r, [(0, "#b5803f"), (0.17, "#8a3f22"), (0.33, "#6f6a3c"), (0.5, "#7d6f66"), (0.66, "#5a3524"), (0.83, "#c4a06a"), (1, "#8f5a33")], interpolation="constant")
hide = mix("#96663c", hue, min(0.3 + mix_, 1)) * (0.68 + 0.35 * nap + 0.15 * gr + 0.15 * soft)
gap  = p.e.smoothstep(0.004, 0.0015)
hide = mix(hide, "#2c1c12", 0.7 * gap + 0.3 * p.e.smoothstep(0.014, 0.004))
thong = mix("#4f3220", "#8a6038", fine)
on   = p.cord.smoothstep(0.02, 0.25)
material(relief=0.03, tile_size=0.5, base=surface(albedo=mix(hide.clamp(), thong, on), roughness=0.8 + 0.1 * nap - 0.25 * on, height=0.55 * p.e.smoothstep(0, 0.022) + 0.07 * nap + 0.06 * gr + on * (0.25 + 0.35 * p.cord)))
