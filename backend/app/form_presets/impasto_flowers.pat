# Thick paint flowers, 40 cm across: blossoms built from single fat dabs of white, rose and orange paint round a dotted heart, scumbled green behind
@pixel(units=5, out="height id p1 p2 kd")
def dabf(x, y):
    best, me, o_p1, o_p2, o_kd = 0, 0, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 5, j % 5
            for k in range(2):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 1641 + q)), y - j - (0 + 1 * rnd(a0, b0, 1642 + q))
                an = 6.2832 * rnd(a0, b0, 1643 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 1644 + q)
                n_ = 6 + floor(4 * rnd(a0, b0, 1644 + q))
                sz = 0.42 + 0.26 * lf
                rr, aa = hypot(u, v) / sz, atan2(v, u)
                hh, e, p1, p2, kd = 0, -1, 0, 0, 0
                z_ = 0.25 + 0.35 * rnd(a0, b0, 1645 + q)
                for w in range(2):
                    t = aa * n_ / 6.2832 + 0.5 * w
                    i_ = floor(t)
                    f = t - i_ - 0.5
                    ln, c = 1 - 0.36 * w, 0.62 - 0.2 * w
                    pu = (rr * cos(f * 6.2832 / n_) - c) / (ln - c + 0.02)
                    pv = rr * sin(f * 6.2832 / n_) / (0.3 - 0.06 * w)
                    d = pu * pu + pv * pv + 0.25 * noise(x, y, 0.14, 0.14, 1646)
                    if d < 1:
                        g = z_ + 0.15 * w + 0.2 * smoothstep(d, 0.35, 0.85) * smoothstep(d, 1.0, 0.92) + 0.1 * pu + 0.03 * sin(pv * 11)
                        if g > hh:
                            hh, e, p1, p2, kd = g, 1, pu, pv, 1 + w
                if rr < 0.24:
                    g = z_ + 0.32 + 0.12 * noise(x, y, 0.06, 0.06, 1647)
                    hh, e, kd = g, 1, 3
                if e > 0 and hh > best:
                    best, me, o_p1, o_p2, o_kd = hh, 1 + a0 + 5 * b0 + 25 * k, p1, p2, kd
    return best, me, o_p1, o_p2, o_kd
thick = 0.6        # thickness of the paint
s    = dabf()
r    = tile_random(s.id, seed=1648).value
fine = fbm(freq=60, octaves=4, gain=0.75, seed=1649)
scum = warp(aniso_noise(scale=(16, 50), octaves=4, gain=0.65, seed=1650), amount=0.08, freq=4, octaves=3, seed=1651)
z    = fbm(freq=4, octaves=4, seed=1652)
hue  = ramp(r, [(0, "#efe8dc"), (0.3, "#e58a9c"), (0.52, "#e8783a"), (0.72, "#d8506a"), (0.88, "#f0c890")], interpolation="constant")
edge_ = (s.p2.abs() + 0.5 * (fine - 0.5)).smoothstep(0.3, 0.9)
col  = mix(hue * 1.02, ramp(r, [(0, "#c8b8b0"), (0.3, "#b04a6a"), (0.52, "#f0c050"), (0.72, "#f0b0b0"), (0.88, "#e08050")], interpolation="constant"), edge_ * 0.6)
col  = mix(col, mix("#e8b428", "#8a4a20", fine.smoothstep(0.5, 0.6)), (s.kd - 2.5).smoothstep(0, 0.01))
bg   = ramp((0.6 * scum + 0.4 * z), [(0.25, "#22463c"), (0.42, "#3a6a4a"), (0.55, "#6f9458"), (0.7, "#a8b878")])
on   = s.height.smoothstep(0.02, 0.06)
material(relief=0.03, tile_size=0.4, base=surface(albedo=mix(bg, col, on), roughness=0.32 + 0.16 * fine, height=(0.5 + thick) * mix(0.16 * scum, s.height, on) + 0.02 * fine))
