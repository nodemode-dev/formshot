# Snowy owl plumage, 30 cm across: white feathers with narrow dark crescents, downy edges
bars = 0.8         # strength of the dark crescents
@pixel(units=6, out="height id a t e barb")
def plumes(x, y):
    best, me, aa, tt, ee, bb = 0, 0, 0, 0, 0, 0
    for k in range(4):
        j = floor(y / 0.75) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 6, j % 8
            dx = x - i - 0.5 - 0.5 * (j % 2) - 0.25 * (rnd(u, v, 821) - 0.5)
            t = (y / 0.75 - j - 0.25 * rnd(u, v, 822)) / 1.9
            dx -= 0.0 * (rnd(u, v, 823) - 0.5) * t
            if t > 0 and t < 1:
                w = 0.75 * (1 - t ** 3.2) ** 0.5 * smoothstep(t, -0.2, 0.5)
                e = w - abs(dx) - 0.08 * (0.5 + 0.5 * noise(dx, (t * 1.425 - 0.5 * abs(dx)), 0.05, 0.3, 826 + u + 6 * v)) * smoothstep(t, 0.3, 0.9)
                if e > 0:
                    z = 0.1 + 0.5 * t + 0.1 * smoothstep(e, 0, 0.14) + 0.1 * (1 - abs(dx) / w) + 0.08 * rnd(u, v, 824)
                    if z > best:
                        best, me, aa, tt, ee = z, 1 + u + 6 * v, dx / w, t, e
                        bb = 0.5 + 0.5 * sin(36 * (t * 1.425 - 0.5 * abs(dx)) + 2 * noise(dx, t, 0.2, 0.2, 825 + u + 6 * v))
    return best, me, aa, tt, ee, bb

p    = plumes()
r    = tile_random(p.id, seed=831).value
q    = tile_random(p.id, seed=832).value
bow  = p.t - 0.1 * p.a * p.a + 0.03 * (fbm(freq=30, octaves=3, gain=0.6, seed=833) - 0.5)
bar  = (0.045 - abs(bow - 0.7)).smoothstep(0, 0.012) + (0.035 - abs(bow - 0.86)).smoothstep(0, 0.012) * r.smoothstep(0.3, 0.35)
bar  = bar.clamp() * (0.75 - abs(p.a)).smoothstep(0, 0.2) * q.smoothstep(0.2, 0.3)
down = fbm(freq=100, octaves=4, gain=0.9, seed=834)
snow = mix("#cdc9c1", "#f0eee8", 0.4 * p.barb + 0.35 * r + 0.3 * down)
col  = mix(snow, "#38322f", (1.15 * bar * bars).clamp()) * (0.8 + 0.2 * p.e.smoothstep(0, 0.1))
material(relief=0.04, tile_size=0.3, base=surface(albedo=col, roughness=0.85, height=p.height + 0.025 * p.barb + 0.02 * down))
