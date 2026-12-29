# Palette knife painting, 40 cm across: broad flat planes of thick paint scraped side by side, streaked where two colours met, sharp ridges at their ends
@pixel(units=4, out="height id p1 p2")
def slabs(x, y):
    best, me, o_p1, o_p2 = 0, 0, 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            a0, b0 = i % 4, j % 4
            for k in range(1):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 1601 + q)), y - j - (0 + 1 * rnd(a0, b0, 1602 + q))
                an = 0.5 + 1.1 * (rnd(a0, b0, 1603 + q) - 0.5) + 1.57 * (rnd(a0, b0, 1603 + q + 9) > 0.7)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 1604 + q)
                s1, s2 = 0.75 + 0.35 * lf, 0.3 + 0.22 * rnd(a0, b0, 1604 + q)
                e = min(s1 - abs(u), s2 - abs(v)) + 0.035 * noise(x, y, 0.25, 0.25, 1605) + 0.02 * noise(x, y, 0.06, 0.06, 1606)
                hh = 0.15 + 0.5 * rnd(a0, b0, 1607 + q) + 0.1 * u / s1 + 0.09 * smoothstep(abs(e - 0.02), 0.035, 0.0) + 0.12 * smoothstep(s1 - u, 0.12, 0.02) * (u > 0)
                p1, p2 = u, v
                if e > 0 and hh > best:
                    best, me, o_p1, o_p2 = hh, 1 + a0 + 4 * b0 + 16 * k, p1, p2
    return best, me, o_p1, o_p2
thick = 0.6        # thickness of the paint
s    = slabs()
r, q = tile_random(s.id, seed=1608).value, tile_random(s.id, seed=1609).value
@pixel(units=4, out="st")
def streak(x, y):
    k = s.id
    return fbm(s.p2 + 0.7 * (k % 5), s.p1 * 0.1 + 0.8 * (k % 4), 0.14, 0.2, 1610, 5, 0.75)
st   = streak().st * 0.5 + 0.5
fine = fbm(freq=60, octaves=4, gain=0.75, seed=1611)
pal  = [(0, "#c8502e"), (0.18, "#e3a03a"), (0.36, "#efe3cc"), (0.52, "#2f6f86"), (0.68, "#1f3a56"), (0.84, "#86a06a")]
a    = ramp(r, pal, interpolation="constant")
b    = ramp(q, pal, interpolation="constant")
col  = mix(a, b, st.smoothstep(0.58, 0.74) * 0.85) * (0.88 + 0.22 * fine)
material(relief=0.018, tile_size=0.4, base=surface(albedo=mix(mix("#8a7a66", "#a8977e", fine), col, s.height.smoothstep(0.02, 0.05)), roughness=0.3 + 0.16 * fine + 0.1 * st, height=(0.5 + thick) * s.height + 0.03 * st))
