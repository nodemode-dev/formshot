# Landing pad, 24 m across: round touch-down target on tarred deck squares, white ring and cross bars, yellow ticks, blue edge lights, burn marks
burnt = 0.5        # scorch marks
@pixel(units=8, out="white yel lamp seam id")
def pad(x, y):
    px, py = x - 4, y - 4
    r, a = hypot(px, py), atan2(py, px)
    x, y = x + 0.5, y + 0.5
    i, j = floor(x) % 8, floor(y) % 8
    s = 0.5 - max(abs(x - floor(x) - 0.5), abs(y - floor(y) - 0.5))
    w = smoothstep(abs(r - 2.9), 0.13, 0.115)
    w = max(w, smoothstep(abs(r - 1.2), 0.09, 0.075) * (abs(abs(px) - abs(py)) > 0.35))
    m, n = max(abs(px), abs(py)), min(abs(px), abs(py))
    w = max(w, smoothstep(n, 0.1, 0.085) * (m > 1.6) * (m < 2.6))
    ye = smoothstep(max(abs(m - 0.62) - 0.12, n - 0.42), 0.012, -0.004)
    t = a / 6.2832 * 48
    ye = max(ye, smoothstep(abs(t - round(t)) * 0.1309 * r, 0.05, 0.04) * (r > 3.15) * (r < 3.4) * (round(t) % 4 != 0))
    t = a / 6.2832 * 12
    lp = smoothstep(hypot((t - round(t)) * 0.5236 * r, r - 3.62), 0.075, 0.055)
    c = 4 - m
    q = (px + py) * 1.25
    ye = max(ye, smoothstep(abs(q - floor(q) - 0.5), 0.26, 0.24) * (n > 3.3) * (4.0 - m > 0.1) * (4 - n > 0.1))
    return w, ye, lp, smoothstep(s, 0.022, 0.01), 1 + i + 8 * j
s    = pad()
k    = aggregate(size=0.004, smallest=0.0012, proud=0.6, seed=1441)
soft = fbm(freq=4, octaves=8, gain=0.65, seed=1442)
fine = fbm(freq=80, octaves=4, gain=0.8, seed=1443)
r    = tile_random(s.id, seed=1444).value
b_   = scatter(count=14, size=0.12, scale=(0.4, 1), softness=1, rough=1, seed=1445).height
brn  = (b_ * 1.2 + soft - 0.75).smoothstep(0, 0.4) * burnt
wea  = (soft + 0.35 * fine - 0.72).smoothstep(0.06, 0)
deck = mix("#4a4d50", "#6a6c6c", 0.35 * r + 0.4 * fine + 0.35 * soft - 0.05)
col  = mix(mix(deck, "#dcdcd4", s.white * wea * 0.92), "#d6a62e", s.yel * wea * 0.92)
col  = mix(mix(col, "#2a2928", brn * 0.75), "#26282a", s.seam * 0.8)
material(relief=0.004, tile_size=24.0, base=surface(albedo=mix(col, "#a8d8ff", s.lamp), roughness=mix(0.82 - 0.14 * wea * max(s.white, s.yel), 0.2, s.lamp), height=0.4 + 0.25 * k.height - 0.4 * s.seam + 0.5 * s.lamp + 0.1 * r, emissive="#4aa0ff" * s.lamp * 5))
