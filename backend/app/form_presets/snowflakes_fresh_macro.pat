# Snow crystals, 2 cm across: six-armed stars, plates and broken branches of new snow lying on each other, magnified
@pixel(units=6, out="h id li")
def flake(x, y):
    h, id, li = 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 6, gy % 6
            dx = x - gx - 0.5 - 0.9 * (rnd(a, b, 254) - 0.5)
            dy = y - gy - 0.5 - 0.9 * (rnd(a, b, 255) - 0.5)
            q, w = rnd(a, b, 256), rnd(a, b, 257)
            t = 0.0 + 6.283 * (rnd(a, b, 258) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 6
            sc = 0.42 + 0.3 * q
            th = atan2(v, u) / 1.0472
            k = th - floor(th) - 0.5
            ax = r * cos(k * 1.0472)
            ay = abs(r * sin(k * 1.0472))
            s = ax / sc
            z = 0
            if s < 1 and s > 0:
                z = smoothstep(ay, 0.032 * sc / 0.5, 0.015)
                for m in range(4):
                    p0 = 0.24 + 0.2 * m + 0.05 * (rnd(a + 5 * m, b, 251) - 0.5)
                    bl = (0.42 - abs(p0 - 0.45) * 0.55) * (0.35 + 0.8 * rnd(a, b + 5 * m, 252))
                    g = abs((s - p0) * 0.866 - ay / sc * 0.5) * sc
                    al = ay / sc
                    if al < bl * 0.7:
                        z = max(z, smoothstep(g, 0.03 * sc / 0.5, 0.012) * 0.9)
                hx = ax / (sc * (0.14 + 0.3 * w * w))
                if hx < 1:
                    z = max(z, 0.62 + 0.3 * smoothstep(abs(hx - 0.86), 0.08, 0.02) + 0.15 * smoothstep(ay, 0.03, 0.01))
            if z > 0.3:
                zz = z * 0.35 + 0.65 * rnd(a, b, 253)
                if zz > h:
                    h, id, li = zz, me, z
    return h, id, li
rimed = 0.4        # frost dust on the crystals
f    = flake()
r    = tile_random(f.id, seed=261).value
c    = scatter(count=900, shape="line", size=0.03, aspect=0.2, scale=(0.3, 1), seed=262)
g    = rocks(size=0.03, smallest=0.008, large=0.4, amount=1, chunky=0.8, rough=0.2, seed=263)
fine = fbm(freq=100, octaves=4, gain=0.95, seed=264)
on   = f.h.smoothstep(0.02, 0.08)
bed  = mix("#6f93b0", "#c3d6e4", (0.6 * g.height + 0.5 * c.height).clamp())
ice  = mix(mix("#c3d9e6", "#f0f0ee", f.li), "#a9c8dc", r * 0.3) * (1 - 0.1 * rimed + 0.2 * rimed * fine)
material(relief=0.075, tile_size=0.02, base=surface(albedo=mix(bed, ice, on), roughness=mix(0.7, 0.15 + 0.5 * rimed * fine, on), height=mix(0.2 * g.height + 0.12 * c.height, 0.3 + 0.8 * f.h, on)))
