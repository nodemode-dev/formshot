# Jamdani muslin, 30 cm across: sheer white cotton with small dense flower sprigs laid in by hand, one sees through the ground
fluff = 0.15       # soft fibres over the threads
@pixel(units=120, out="color height id side twist open")
def cloth(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    n, m = floor(x / 24), floor(y / 24)
    u, v = x - 24 * n - 12, y - 24 * m - 12
    if (n + m) % 2 == 1:
        u = -u
    lx, ly = u + 2 + 0.12 * v * v * 0.5, v
    r, t_ = hypot(u, v + 5), atan2(v + 5, u)
    on = (r < 3.4 + 1.7 * cos(5 * t_) and r > 1)
    on = max(on, abs(u + 0.05 * (v - 3) * (v - 3) - 0.6) < 0.5 and v > -2 and v < 10)
    on = max(on, ((u - 3.6) * 0.8 + (v - 3) * 0.6) ** 2 / 9 + ((v - 3) * 0.8 - (u - 3.6) * 0.6) ** 2 / 1.6 < 1)
    on = max(on, ((u + 4) * 0.8 - (v - 6) * 0.6) ** 2 / 9 + ((v - 6) * 0.8 + (u + 4) * 0.6) ** 2 / 1.6 < 1)
    w_ = 0.27
    t = 0
    side = 0
    if abs(a) < w_:
        t = 0.5 * sqrt(1 - (a / w_) ** 2) * (0.8 + 0.2 * ((i + j) % 2))
    if abs(b) < w_ and t < 0.45:
        t, side = 0.45 * sqrt(1 - (b / w_) ** 2), 1
    if on > 0:
        t, side = 0.55 + 0.45 * sqrt(max(1 - (b / 0.56) ** 2, 0)), 1
    return mix("#dcd8cc", "#efede6", on), t, 1 + i + 130 * side + 260 * on, side, 0.5, t > 0
w    = cloth()
fib  = mix(aniso_noise(scale=(600, 30), octaves=3, gain=0.8, seed=435), aniso_noise(scale=(30, 600), octaves=3, gain=0.8, seed=395), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=280)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=47)
r    = tile_random(w.id, seed=789).value
body = w.color * (0.6 + 0.3 * w.height + 0.14 * fib + 0 * w.twist + 0.06 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
body = mix("#aab4b8", body, w.open)
material(relief=0.004, tile_size=0.3, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
