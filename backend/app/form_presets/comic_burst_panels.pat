# Comic burst, 1.2 m across: jagged star bursts in yellow and red with rays behind, thick ink lines, dotted corners
rays = 16          # rays behind each burst (10 to 24)
@pixel(units=2, out="kind ink")
def burst(x, y):
    i, j = floor(x), floor(y)
    ii, jj = i % 2, j % 2
    k = ii + 2 * jj
    px, py = x - i - 0.5, y - j - 0.5
    r, a = hypot(px, py), atan2(py, px) / 6.2832
    n = 11 + 2 * k
    s = a * n + rnd(k, 1, 571)
    t = abs(s - floor(s) - 0.5) * 2
    w = floor(s) % n
    ro = 0.24 + 0.15 * t + 0.07 * (rnd(w, k, 572) - 0.5)
    ri = ro - 0.075
    core = ri - 0.07
    m = max(abs(px), abs(py))
    q = a * rays
    kd = (q - floor(q) > 0.5) + 0
    dd = min(abs(r - ro), abs(r - ri)) * (0.45 + 0.4 * r)
    if r < ro:
        kd = 2
    if r < ri:
        kd = 3
    if r < core:
        u, v = px * 26, py * 26
        kd = 4 + (hypot(u - floor(u) - 0.5, v - floor(v) - 0.5) < 0.1 + 0.33 * (0.5 - py * 1.6))
    f = 0.02 + 0.006 * noise(x, y, 0.1, 0.1, 573)
    ink = max(smoothstep(m, 0.5 - f, 0.507 - f), smoothstep(dd, 0.0085, 0.0045))
    return kd + 6 * ((ii + jj) % 2), ink
s    = burst()
col  = ramp(s.kind / 12, [(0, "#3f9fd0"), (0.0417, "#74c0e0"), (0.125, "#eeeade"), (0.2083, "#e8432f"), (0.2917, "#f2c230"), (0.375, "#ea8a2c"), (0.4583, "#e0708c"), (0.5417, "#f0a4b0"), (0.625, "#eeeade"), (0.7083, "#3f62b0"), (0.7917, "#7fd0a8"), (0.875, "#3fa088")], interpolation="constant")
fine = fbm(freq=90, octaves=4, gain=0.85, seed=574)
soft = fbm(freq=4, octaves=5, seed=575)
material(relief=0.0012, tile_size=1.2, base=surface(albedo=mix(col, "#24242b", s.ink) * (0.86 + 0.16 * fine + 0.1 * soft), roughness=0.5 + 0.2 * fine, height=0.4 + 0.3 * fine + 0.25 * s.ink))
