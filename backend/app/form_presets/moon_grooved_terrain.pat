# Grooved ice moon, 1000 m across: bright lanes of parallel furrows, each patch ruled its own way, cutting old dark cratered ground
@pixel(units=5, out="edge id u v")
def pat(x, y):
    X = x + 0.1 * fbm(x, y, 0.7, 0.7, 158, 4)
    Y = y + 0.1 * fbm(x, y, 0.7, 0.7, 159, 4)
    f1, f2, me, uu, vv = 9, 9, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(X) + i, floor(Y) + j
            a, b = gx % 5, gy % 5
            dx = X - gx - 0.5 - 0.95 * (rnd(a, b, 151) - 0.5)
            dy = Y - gy - 0.5 - 0.95 * (rnd(a, b, 152) - 0.5)
            d = hypot(dx, 1.0 * dy)
            if d < f1:
                t = 6.283 * rnd(a, b, 153)
                f2, f1, me = f1, d, 1 + a + b * 5
                uu, vv = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            elif d < f2:
                f2 = d
    return f2 - f1, me, uu, vv

p    = pat()
@pixel(units=5, out="groove dark")
def rule(x, y):
    q = rnd(p.id, 1, 161)
    dk = 1 if q > 0.68 else 0
    f = p.u * (7 + 6 * rnd(p.id, 2, 161)) + 0.12 * p.v * p.v
    g = f - floor(f)
    k = rnd(floor(f) + 50, p.id, 162)
    return (1 - abs(g * 2 - 1)) ** 0.8 * (0.4 + 0.6 * k), dk
@pixel(units=16, out="h br")
def pits(x, y):
    h, br = 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 16, gy % 16
            dx = x - gx - 0.5 - 0.8 * (rnd(a, b, 163) - 0.5)
            dy = y - gy - 0.5 - 0.8 * (rnd(a, b, 164) - 0.5)
            q, w = rnd(a, b, 165), rnd(a, b, 166)
            t = 0.0 + 6.283 * (rnd(a, b, 167) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 16
            s = 0.12 + 0.34 * q ** 3
            e = r / s
            if w > 0.45 and e < 1.8:
                h += s * (0.9 * smoothstep(abs(e - 1.05), 0.4, 0) - 1.5 * smoothstep(e, 1, 0.3))
                br = max(br, smoothstep(e, 1.8, 0.7) * smoothstep(q, 0.6, 0.65))
    return h, br
young = 0.6        # brightness of the furrowed lanes
r_, c = rule(), pits()
fine = fbm(freq=70, octaves=5, gain=0.85, seed=171)
soft = fbm(freq=4, octaves=7, gain=0.62, seed=172)
tone = tile_random(p.id, seed=173).value
lit  = mix("#a9a59c", "#dcdad2", 0.5 * r_.groove + 0.3 * tone + 0.2 * young) * (0.8 + 0.3 * fine)
drk  = mix("#5d564e", "#7c7266", soft) * (0.75 + 0.5 * fine)
col  = mix(mix(lit, drk, r_.dark), "#e6e4dc", c.br * 0.65)
h    = 0.4 + mix(0.34 * r_.groove, 0.22 * soft + 0.12, r_.dark) + 0.8 * c.h - 0.2 * (0.05 - p.edge).smoothstep(0, 0.05) + 0.04 * fine
material(relief=0.035, tile_size=1000, base=surface(albedo=col, roughness=0.8, height=h))
