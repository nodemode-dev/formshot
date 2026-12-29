# Moon jellyfish, 80 cm across: drifting glassy discs with four pale horseshoes and a fringe of hairs, one over another in blue water
glow = 0.6         # light in the bells
@pixel(units=4, out="bell ring fringe id")
def swarm(x, y):
    b, k, f, me = 0, 0, 0, 0
    for g in range(25):
        i, j = floor(x) + g % 5 - 2, floor(y) + floor(g / 5) - 2
        u, v = i % 4, j % 4
        dx, dy = x - i - rnd(u, v, 2211), y - j - rnd(u, v, 2212)
        s = 0.34 + 0.3 * rnd(u, v, 2213)
        th = atan2(dy, dx) + 6 * rnd(u, v, 2214)
        d = hypot(dx, dy * (1 + 0.2 * rnd(u, v, 2215))) / s
        d = d * (1 + 0.007 * cos(8 * th))
        if rnd(u, v, 2216) > 0.25:
            q = th / 1.5708
            q = abs(q - floor(q) - 0.5) * 1.5708
            px = d * cos(q) - 0.34
            py = d * sin(q)
            h = hypot(px, py)
            horse = smoothstep(abs(h - 0.17), 0.055, 0.02) * smoothstep(px, 0.13, 0.06)
            if d < 1:
                b = b + (0.35 + 0.4 * (1 - d * d) + 0.5 * smoothstep(d, 0.86, 0.97)) * (1 - 0.4 * b)
                k = max(k, horse)
                me = 1 + u + 4 * v
            hair = smoothstep(cos(th * 90), 0.2, 0.9) * smoothstep(d, 1.16, 1.0) * (d > 0.98)
            f = max(f, hair)
    return min(b, 1.2), k, f, me
j    = swarm()
soft = fbm(freq=2, octaves=5, gain=0.5, seed=2221)
fine = fbm(freq=60, octaves=4, gain=0.7, seed=2222)
sea  = mix("#17456b", "#2a78a0", soft.smoothstep(0.25, 0.75))
rad  = (j.bell * (0.45 + 0.5 * glow)).clamp()
col  = mix(sea, mix("#9fc6dc", "#e3eef2", j.bell.smoothstep(0.4, 1.1)), rad * 0.8)
col  = mix(col, "#f0dbe6", j.ring * 0.85)
col  = mix(col, "#cfe3ec", j.fringe * 0.5)
material(relief=0.03, tile_size=0.8, base=surface(albedo=col, roughness=0.14 + 0.08 * fine, height=0.7 * j.bell + 0.12 * j.ring + 0.05 * j.fringe))
