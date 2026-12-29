# Oil paint laid on with a knife, 40 cm across: short thick strokes of blue, green and gold with ridges at their ends
thick = 0.7        # thickness of the paint
@pixel(units=9, out="height id u v")
def dabs(x, y):
    best, me, uu, vv = 0, 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(5):
        for n in range(5):
            i, j = i0 + m - 2, j0 + n - 2
            a0, b0 = (i + 9) % 9, (j + 9) % 9
            for k in range(2):
                q = 20 * k
                px, py = x - i - rnd(a0, b0, 1 + q), y - j - rnd(a0, b0, 2 + q)
                an = 0.6 + 1.3 * noise(i + 0.5, j + 0.5, 4, 4, 3) + 0.8 * (rnd(a0, b0, 4 + q) - 0.5)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                e = min(1.05 - abs(u), 0.42 - abs(v)) + 0.07 * fbm(x, y, 0.25, 0.25, 6 + q)
                if e > 0:
                    h = rnd(a0, b0, 5 + q) * 0.6 + 0.2 + 0.18 * smoothstep(abs(v), 0.28, 0.4) + 0.2 * smoothstep(u, 0.7, 1.0)
                    if h > best:
                        best, me, uu, vv = h, 1 + a0 + 9 * b0 + 81 * k, u, v
    return best, me, uu, vv
s    = dabs()
r, q = tile_random(s.id, seed=1).value, tile_random(s.id, seed=2).value
hair = 0.5 + 0.5 * sin(s.v * 70 + 5 * fbm(freq=20, octaves=4, seed=3))
soft = fbm(freq=30, octaves=5, gain=0.65, seed=4)
zone = fbm(freq=2, octaves=3, gain=0.5, seed=5)
base_ = ramp((0.55 * r + 0.75 * (zone - 0.5) + 0.25).clamp(), [(0, "#17305e"), (0.22, "#2a63a3"), (0.42, "#3f9aa0"), (0.58, "#7fae5a"), (0.74, "#e0b23c"), (0.88, "#ece0bd"), (1, "#c2562f")])
col  = mix(base_, ramp(q, [(0, "#f0e6c8"), (0.5, "#1f3f73"), (1, "#d98a3a")]), (hair * 0.4 + 0.3 * soft - 0.35).clamp())
material(relief=0.02, tile_size=0.4, base=surface(albedo=col, roughness=0.32 + 0.14 * soft, height=thick * s.height + 0.06 * hair + 0.06 * soft))
