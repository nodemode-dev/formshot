# Swirling oil paint, 40 cm across: short thick strokes that follow big whirls, moss and sea green with rust and cream at the hearts, ridged by the bristles
@helper
def edd(x, y):
    vx, vy = 0.35, 0.15
    for m in range(3):
        for n in range(3):
            i, j = floor(x / 8) + m - 1, floor(y / 8) + n - 1
            a, b = i % 2, j % 2
            px, py = x - 8 * i - 1 - 6 * rnd(a, b, 1626), y - 8 * j - 1 - 6 * rnd(a, b, 1627)
            r = hypot(px, py) + 0.4
            w = (1 - 2 * ((a + b) % 2)) * smoothstep(r, 6.5, 0.5) * 2 / r
            vx += -py * w
            vy += px * w
    return atan2(vy, vx)
@pixel(units=16, out="height id p1 p2")
def dabs(x, y):
    best, me, o_p1, o_p2 = 0, 0, 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            a0, b0 = i % 16, j % 16
            for k in range(1):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 1621 + q)), y - j - (0 + 1 * rnd(a0, b0, 1622 + q))
                an = edd(a0 + 0.5, b0 + 0.5) + 0.35 * (rnd(a0, b0, 1623 + q) - 0.5)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 1624 + q)
                e = min(1.15 - abs(u), 0.3 - abs(v + 0.12 * u * u)) + 0.06 * noise(x, y, 0.3, 0.3, 1624 + q)
                hh = 0.2 + 0.5 * rnd(a0, b0, 1625 + q) + 0.16 * smoothstep(abs(v + 0.12 * u * u), 0.12, 0.28) + 0.12 * smoothstep(u, 0.7, 1.05)
                p1, p2 = u, v + 0.12 * u * u
                if e > 0 and hh > best:
                    best, me, o_p1, o_p2 = hh, 1 + a0 + 16 * b0 + 256 * k, p1, p2
    return best, me, o_p1, o_p2
thick = 0.6        # thickness of the paint
@pixel(units=16, out="eye")
def eyes(x, y):
    d = 9
    for m in range(3):
        for n in range(3):
            i, j = floor(x / 8) + m - 1, floor(y / 8) + n - 1
            a, b = i % 2, j % 2
            d = min(d, hypot(x - 8 * i - 1 - 6 * rnd(a, b, 1626), y - 8 * j - 1 - 6 * rnd(a, b, 1627)))
    return clamp(d / 5.5, 0, 1)
s    = dabs()
r    = tile_random(s.id, seed=1628).value
z    = eyes().eye
hair = 0.5 + 0.5 * sin(s.p2 * 52 + 3 * fbm(freq=30, octaves=3, seed=1629))
fine = fbm(freq=60, octaves=4, gain=0.75, seed=1630)
col  = ramp((z + 0.34 * (r - 0.5)).clamp(), [(0, "#a83e28"), (0.16, "#d0683c"), (0.28, "#ecd9b4"), (0.42, "#a8bc94"), (0.58, "#5f9478"), (0.78, "#2f6458"), (1, "#28443e")])
col  = mix(col, ramp(tile_random(s.id, seed=1631).value, [(0, "#eadcb8"), (0.5, "#8a9a50"), (1, "#244a48")]), (hair * fine).smoothstep(0.38, 0.6) * 0.5)
material(relief=0.024, tile_size=0.4, base=surface(albedo=mix("#4f5a4c", col, s.height.smoothstep(0.02, 0.05)), roughness=0.3 + 0.18 * fine, height=(0.5 + thick) * s.height + 0.08 * hair))
