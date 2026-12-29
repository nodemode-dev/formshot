# Cut nautilus shells, 60 cm across: sliced spirals showing curved chamber walls and pearl lining, set on slate
pearl = 0.6        # pearl in the chambers
@pixel(units=3, out="wall room id on f")
def cut(x, y):
    best, rm, me, oo, ff = 0, 0, 0, 0, 0
    for g in range(9):
        i, j = floor(x) + g % 3 - 1, floor(y) + floor(g / 3) - 1
        u, v = i % 3, j % 3
        dx, dy = x - i - 0.5, y - j - 0.5
        flip = 1 - 2 * ((u + v) % 2)
        dx = dx * flip
        th = atan2(dy, dx) + 1.2 + 1.5708 * u
        th = th - 6.2832 * floor(th / 6.2832)
        d = hypot(dx, dy)
        grow = 0.178
        k = log(max(d, 0.004) / 0.16) / grow
        n = floor((k - th) / 6.2832) + 1
        an = th + 6.2832 * n
        outer = 0.16 * exp(grow * an)
        inner = outer * exp(-grow * 6.2832)
        f = (d - inner) / (outer - inner)
        inside = (an < 6.2832) * (an > -14)
        if inside > 0.5:
            w = max(smoothstep(outer - d, 0.032 * outer + 0.004, 0.02 * outer + 0.002), smoothstep(d - inner, 0.012, 0.006) * 0.8)
            s = (an + 0.55 * (f - 0.5) ** 2 * 4 - 0.55) * 2.75
            q = abs(s - floor(s) - 0.5) * 2
            sep = smoothstep(q, 0.86, 0.93) * (an < 4.6)
            pipe = smoothstep(abs(f - 0.5), 0.06, 0.04) * smoothstep(q, 0.45, 0.6) * (an < 4.6)
            best, rm, me, oo, ff = max(max(w, sep), pipe), rnd(floor(s) + 60, u + 3 * v, 2311), 1 + u + 3 * v, 1, f
    return best, rm, me, oo, ff
c    = cut()
soft = fbm(freq=6, octaves=4, gain=0.5, seed=2321)
fine = fbm(freq=80, octaves=5, gain=0.8, seed=2322)
nacre = ramp(0.7 * c.f + 0.4 * soft, [(0.15, "#a8927a"), (0.35, "#d6c4b4"), (0.5, "#dcd0d8"), (0.68, "#c4d6d0"), (0.9, "#e6d4b8")]) * (0.55 + 0.35 * c.f + 0.15 * c.room)
shell = mix("#efe6d4", "#d9b48a", fine * 0.6)
slate = mix("#3a4046", "#5f676c", 0.6 * fine + 0.4 * soft)
col  = mix(slate, mix(nacre, shell, c.wall), c.on)
material(relief=0.045, tile_size=0.6, base=surface(albedo=col, roughness=mix(0.75, mix(0.42 - 0.3 * pearl, 0.3, c.wall), c.on), height=0.05 * fine + c.on * (0.25 + 0.65 * c.wall) - 0.12 * c.on * (1 - c.wall) * (1 - c.f)))
