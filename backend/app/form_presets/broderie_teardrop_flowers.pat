# Cutwork cotton, 20 cm across: open teardrop petals round a hole, padded leaves on curved stems and rows of dots, white cambric with a cool blue shadow
puff = 0.5         # how far the stitching stands up
@pixel(units=4, out="d rim ray sat")
def cut(x, y):
    d, rim, ray, sat = 9, 0, 0, 0
    for k in range(2):
        px, py = x - 1 - 2 * k, y - 1 - 2 * k
        px, py = px - 4 * round(px / 4), py - 4 * round(py / 4)
        r, a = hypot(px, py), atan2(py, px)
        n = floor(a / 1.0472) * 1.0472 + 0.5236
        u, v = px * cos(n) + py * sin(n), py * cos(n) - px * sin(n)
        s = (u - 0.24) / 0.5
        wd = 0.17 * sqrt(max(s, 0)) * sqrt(max(1 - s, 0)) * (0.7 + 1.5 * s)
        e = abs(v) - wd
        if s <= 0 or s >= 1:
            e = min(hypot(u - 0.24, v), hypot(u - 0.74, v))
        e = min(e, abs(r - 0) - 0.11)
        if e < d:
            d = e
            rim = sqrt(max(1 - ((d - 0.035) / 0.04) ** 2, 0))
            ray = sin(60 * (u + v * (1 - 2 * (v < 0))) * (r > 0.17) + a * 18 * (r <= 0.17))
    yy = y - 0.42 * cos(1.5708 * x) + 0.05
    for m in range(2):
        zz = yy - 2 * m
        zz = zz - 4 * round(zz / 4)
        sat = max(sat, sqrt(max(1 - (zz / 0.035) ** 2, 0)))
        b = (x * 2 - floor(x * 2) - 0.5) * 1.35
        lx, ly = b / 2 * 0.8 + zz * 0.6 * (1 - 2 * (floor(x * 2) % 2)) - 0.0, zz * 0.8 - b / 2 * 0.6 * (1 - 2 * (floor(x * 2) % 2))
        o = 1 - (ly / 0.24) ** 2 - (lx / 0.09) ** 2
        if o > 0 and abs(zz) > 0.02:
            sat = max(sat, sqrt(o))
            ray = sin(50 * ly)
    return d, rim, ray, sat
c    = cut()
gx, gy = aniso_noise(scale=(300, 50), octaves=3, gain=0.8, seed=670), aniso_noise(scale=(50, 300), octaves=3, gain=0.8, seed=204)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=587)
soft = fbm(freq=4, octaves=5, gain=0.55, seed=635)
on   = c.d.smoothstep(0, 0.012)
st   = max(c.rim, c.sat)
thr  = 0.5 + 0.5 * c.ray
pull = st.blur(0.02)
cloth = mix("#c6cdd4", "#ecedec", (0.35 * gx + 0.35 * gy + 0.3 * soft).clamp()) * (0.93 + 0.12 * fuzz)
body = mix(cloth * (1 - 0.14 * pull), mix("#c6cdd4", "#ecedec", 0.45 + 0.55 * thr) * 1.02, st.smoothstep(0.1, 0.5))

material(relief=0.005, tile_size=0.2, base=surface(albedo=mix("#4a4642", body, on), roughness=0.86 - 0.2 * st, height=on * (0.42 + 0.06 * (gx + gy) + 0.12 * soft + st * (0.2 + 0.55 * puff) * (0.75 + 0.25 * thr)), opacity=on))
