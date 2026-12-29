# Pressed steel ceiling, 1.2 m across: stamped panel with an oval medallion, a wreath of leaves, beaded frame and fan corners, bare old tin
rust = 0.3         # rust along the seams
@pixel(units=2, out="height seam")
def form(x, y):
    x, y = (x + 0.31) % 2, (y + 0.31) % 2
    a, b = x - floor(x) - 0.5, y - floor(y) - 0.5
    ax, ay = abs(a), abs(b)
    m = max(ax, ay)
    z = 0.2 + 0.3 * smoothstep(abs(m - 0.47), 0.028, 0.008)
    r, t = hypot(a, b), atan2(b, a)
    z += 0.35 * sqrt(max(1 - (r / 0.12) ** 2, 0)) * (0.7 + 0.3 * abs(cos(6 * t)))
    k = t / 6.2832 * 24
    f = k - floor(k) - 0.5
    s = 1 - 2 * (floor(k) % 2)
    le = 1 - hypot((r - 0.245 - 0.022 * s) / 0.052, (f + 0.35 * (r - 0.245) * 8) * r * 0.27 / 0.024)
    z += 0.45 * smoothstep(le, 0, 0.5) * (0.8 + 0.2 * smoothstep(abs(f), 0.02, 0.12))
    z += 0.16 * smoothstep(abs(r - 0.165), 0.012, 0.003)
    z += 0.2 * smoothstep(abs(r - 0.33), 0.016, 0.005)
    n = t / 6.2832 * 60
    g = hypot((n - floor(n) - 0.5) * r * 6.2832 / 60, r - 0.33)
    z = max(z, 0.2 + 0.36 * sqrt(max(1 - (g / 0.0155) ** 2, 0)))
    q = hypot(0.44 - ax, 0.44 - ay)
    w = atan2(0.44 - ay, 0.44 - ax) / 1.5708 * 5
    if q < 0.18 and r > 0.35 and m < 0.445:
        z = max(z, 0.22 + 0.4 * smoothstep(q, 0.18, 0.14) * abs(sin(3.1416 * w)) ** 0.5 * smoothstep(q, 0.02, 0.05))
    return z, smoothstep(m, 0.488, 0.497)
m    = form()
d    = fine_detail(size=0.02, specks=0.35, pits=0.3, seed=242)
soft = fbm(freq=5, octaves=9, gain=0.68, seed=249)
low  = 1 - cavity(m.height, radius=0.008, strength=9)
red  = (soft + 0.3 * m.seam + 0.15 * low - 0.8 + 0.4 * rust).smoothstep(0, 0.06).threshold(0.5)
tin  = mix(mix("#8f9291", "#bfc1bf", 0.5 * d.tone + 0.5 * soft), "#75716a", low * 0.6)
material(relief=0.022, tile_size=1.2, base=surface(albedo=mix(tin, mix("#6e452e", "#9c6c4a", d.tone), red), metallic=1 - red, roughness=mix(0.38 + 0.16 * d.tone + 0.1 * low, 0.88, red), height=m.height - 0.3 * m.seam + 0.015 * d.height))
