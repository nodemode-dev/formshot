# Graffiti bubble shapes, 2.4 m across: fat puffed spray forms with black outlines, white gloss dashes and colour fades, drop shadow and drips, on grey concrete, no letters
@pixel(units=3, out="height id rm gy gl")
def blobs(x, y):
    best, me, o_rm, o_gy, o_gl = 0, 0, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 3, j % 3
            for k in range(2):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 2471 + q)), y - j - (0 + 1 * rnd(a0, b0, 2472 + q))
                an = 0.7 * (rnd(a0, b0, 2473 + q) - 0.5)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 2474 + q)
                sz = 0.44 + 0.18 * lf
                rr, aa = hypot(u, v * 1.15), atan2(v, u)
                n_ = 2 + floor(3 * rnd(a0, b0, 2474 + q))
                e = sz * (1 + 0.2 * cos(n_ * aa + 1) + 0.1 * cos((n_ + 2) * aa + 4 * lf)) - rr
                hh = 0.2 + 0.7 * rnd(a0, b0, 2475 + q)
                d2 = hypot(px - 0.09, py - 0.11)
                rm = e
                gy = clamp(0.5 + 0.7 * py / sz + 0.12 * noise(x, y, 0.3, 0.3, 2476), 0, 1)
                gl = smoothstep(abs(e - 0.11), 0.026, 0.016) * (abs(aa + 2.2) < 0.55)
                gl = max(gl, smoothstep(abs(e - 0.11), 0.026, 0.016) * (abs(aa + 1.35) < 0.12))
                if e > 0 and hh > best:
                    best, me, o_rm, o_gy, o_gl = hh, 1 + a0 + 3 * b0 + 9 * k, rm, gy, gl
    return best, me, o_rm, o_gy, o_gl
fresh = 0.7        # freshness of the paint
s    = blobs()
r    = tile_random(s.id, seed=2477).value
c    = cast_concrete(ties=[(0.5, 0.5)], repeat=(2, 2), seed=2478)
mist = fbm(freq=120, octaves=3, gain=0.95, seed=2479)
fine = fbm(freq=60, octaves=4, gain=0.8, seed=2480)
soft = fbm(freq=4, octaves=7, gain=0.62, seed=2481)
on   = s.height.smoothstep(0.02, 0.04)
sh   = on.offset(shift=(0.022, 0.028)) * (1 - on)
hz   = (on.blur(0.02) * 0.9 - mist * 0.7).smoothstep(0, 0.3) * (1 - on)
top_ = ramp(r, [(0, "#f2c62c"), (0.22, "#3fc0d8"), (0.42, "#f07aa8"), (0.62, "#8fd05a"), (0.82, "#f08a3a")], interpolation="constant")
low_ = ramp(r, [(0, "#e2582c"), (0.22, "#3050b0"), (0.42, "#8a3aa0"), (0.62, "#1f8a78"), (0.82, "#c02c4c")], interpolation="constant")
fill = mix(top_, low_, (s.gy + 0.35 * (mist - 0.5)).clamp())
out_ = (0.045 - s.rm).smoothstep(0, 0.008)
run  = trickle(on * out_, length=0.12, spacing=0.03, chance=0.25, width=0.006, seed=2482).out.smoothstep(0.3, 0.6)
wall = mix("#83817c", "#a9a69e", c.tone) * (0.8 + 0.35 * fine)
col  = mix(mix(wall, "#c8b8d8", hz * 0.5), "#3a3048", sh * 0.85)
col  = mix(col, mix(mix(fill, "#f0ede6", s.gl), "#26242c", out_), on)
col  = mix(col, "#26242c", run * (1 - on))
wo   = (soft + 0.3 * (fine - 0.5) - 0.42 - 0.35 * fresh).smoothstep(0, 0.03)
material(relief=.005, tile_size=2.4, base=surface(albedo=mix(col, wall, wo), roughness=0.8 - 0.35 * on * (1 - wo) + 0.1 * fine, height=0.7 * c.height + 0.05 * on * (1 - wo) + 0.03 * fine))
