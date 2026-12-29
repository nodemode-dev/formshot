# Niello strapwork, 6 cm across: silver with black sulphide filled into the engraving, bands that pass over and under in a knot
rubbed = 0.3       # niello rubbed thin
@pixel(units=4, out="band line dots")
def form(x, y):
    x, y = (x + 0.3) % 4, (y + 0.3) % 4
    best, ln = 0, 0
    top = -9
    for k in range(4):
        if k < 2:
            u, v = x, y
        else:
            u, v = y, x
        s = 1 - 2 * (k % 2)
        c = v - 0.3 * s * sin(3.1416 * u) 
        j = round(c / 2 - 0.25 * (k % 2) * 0) * 2
        d = abs(c - j) / sqrt(1 + (0.3 * 3.1416 * cos(3.1416 * u)) ** 2)
        if d < 0.135:
            z = s * cos(3.1416 * u) * (1 if k < 2 else -1) + 0.3 * (k < 2) * cos(3.1416 * v)
            if z > top:
                top = z
                best = smoothstep(d, 0.128, 0.115)
                ln = smoothstep(abs(d - 0.07), 0.016, 0.006)
    a, b = x - floor(x) - 0.5, y - floor(y) - 0.5
    r, t = hypot(a, b), atan2(b, a)
    fl = smoothstep(0.16 + 0.05 * cos(4 * t) - r, 0, 0.015) * smoothstep(r, 0.035, 0.05)
    if top < -8:
        best = fl
    return best, ln, fl
m    = form()
silver = (m.band * (1 - m.line)).clamp()
fine = fbm(freq=100, octaves=3, gain=0.9, seed=469)
soft = fbm(freq=6, octaves=8, gain=0.68, seed=476)
on   = max(silver, (fbm(freq=50, octaves=5, gain=0.75, seed=483) - 0.86 + 0.3 * rubbed).smoothstep(0, 0.02)).threshold(0.5)
scr  = scratches(count=260, length=(0.02, 0.12), width=0.0007, angle_spread=180, curve=0.2, seed=490)
material(relief=0.003, tile_size=0.06, base=surface(albedo=mix(mix("#24262c", "#3a3d45", 0.5 * fine + 0.5 * soft), mix("#d2d0ca", "#f0eee8", 0.6 * soft + 0.4 * scr), on), metallic=on, roughness=mix(0.3 + 0.15 * fine, 0.14 + 0.14 * scr + 0.1 * soft, on), height=0.5 + 0.12 * on + 0.03 * fine - 0.05 * scr))
