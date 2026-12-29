# Kingfisher plumage, 6 cm across: tiny midnight feathers, each with one electric turquoise fleck
glow = 0.7         # brightness of the turquoise
@pixel(units=12, out="height id a t e barb")
def plumes(x, y):
    best, me, aa, tt, ee, bb = 0, 0, 0, 0, 0, 0
    for k in range(4):
        j = floor(y / 0.75) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 12, j % 16
            dx = x - i - 0.5 - 0.5 * (j % 2) - 0.2 * (rnd(u, v, 941) - 0.5)
            t = (y / 0.75 - j - 0.2 * rnd(u, v, 942)) / 2.3
            dx -= 0.0 * (rnd(u, v, 943) - 0.5) * t
            if t > 0 and t < 1:
                w = 0.575 * (1 - t ** 2.0) ** 0.5 * smoothstep(t, -0.2, 0.5)
                e = w - abs(dx) - 0.04 * (0.5 + 0.5 * noise(dx, (t * 1.725 - 0.9 * abs(dx)), 0.05, 0.3, 946 + u + 12 * v)) * smoothstep(t, 0.3, 0.9)
                if e > 0:
                    z = 0.1 + 0.5 * t + 0.1 * smoothstep(e, 0, 0.14) + 0.1 * (1 - abs(dx) / w) + 0.08 * rnd(u, v, 944)
                    if z > best:
                        best, me, aa, tt, ee = z, 1 + u + 12 * v, dx / w, t, e
                        bb = 0.5 + 0.5 * sin(26 * (t * 1.725 - 0.9 * abs(dx)) + 2 * noise(dx, t, 0.2, 0.2, 945 + u + 12 * v))
    return best, me, aa, tt, ee, bb

p    = plumes()
r    = tile_random(p.id, seed=951).value
fleck = (0.38 - abs(p.a)).smoothstep(0, 0.16) * p.t.smoothstep(0.66, 0.76) * p.t.smoothstep(1.0, 0.93)
back = waves(shape="sine", freq=(1, 0)).smoothstep(0.62, 0.9)
navy = mix("#1e2f52", "#2c5a80", 0.5 * r + 0.4 * p.barb)
cyan = ramp(0.55 * r + 0.4 * p.barb, [(0, "#1a86b8"), (0.5, "#2fc3dd"), (1, "#8cecee")])
col  = mix(navy, cyan, (max(fleck, back * p.t.smoothstep(0.4, 0.7)) * (0.35 + 0.8 * glow)).clamp())
material(relief=0.035, tile_size=0.06, base=surface(albedo=col * (0.7 + 0.35 * p.barb), roughness=0.5 - 0.2 * p.barb, height=p.height + 0.035 * p.barb))
