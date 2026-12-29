# Barn owl plumage, 15 cm across: golden buff feathers veiled in pearl grey, each tip with a black and white drop
veil = 0.6         # grey veil over the gold
@pixel(units=9, out="height id a t e barb")
def plumes(x, y):
    best, me, aa, tt, ee, bb = 0, 0, 0, 0, 0, 0
    for k in range(4):
        j = floor(y / 0.9) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 9, j % 10
            dx = x - i - 0.5 - 0.5 * (j % 2) - 0.2 * (rnd(u, v, 801) - 0.5)
            t = (y / 0.9 - j - 0.2 * rnd(u, v, 802)) / 2.1
            dx -= 0.0 * (rnd(u, v, 803) - 0.5) * t
            if t > 0 and t < 1:
                w = 0.675 * (1 - t ** 2.2) ** 0.5 * smoothstep(t, -0.2, 0.5)
                e = w - abs(dx) - 0.05 * (0.5 + 0.5 * noise(dx, (t * 1.89 - 0.6 * abs(dx)), 0.05, 0.3, 806 + u + 9 * v)) * smoothstep(t, 0.3, 0.9)
                if e > 0:
                    z = 0.1 + 0.5 * t + 0.1 * smoothstep(e, 0, 0.14) + 0.1 * (1 - abs(dx) / w) + 0.08 * rnd(u, v, 804)
                    if z > best:
                        best, me, aa, tt, ee = z, 1 + u + 9 * v, dx / w, t, e
                        bb = 0.5 + 0.5 * sin(40 * (t * 1.89 - 0.6 * abs(dx)) + 2 * noise(dx, t, 0.2, 0.2, 805 + u + 9 * v))
    return best, me, aa, tt, ee, bb

p    = plumes()
r    = tile_random(p.id, seed=811).value
pep  = fbm(freq=64, octaves=4, gain=0.85, seed=812)
wide = fbm(freq=3, octaves=4, gain=0.5, seed=813)
gold = mix("#d9a052", "#f0cd8c", 0.5 * r + 0.4 * p.barb)
grey = mix("#7d7a78", "#d8d4cc", (pep * 1.6 - 0.3).clamp())
col  = mix(gold, grey, (p.t.smoothstep(0.5, 0.85) * (0.3 + wide)).clamp() * veil)
spot = (0.16 - abs(p.a)).smoothstep(0, 0.08)
col  = mix(col, "#2e2926", spot * p.t.smoothstep(0.76, 0.8) * p.t.smoothstep(0.93, 0.9))
col  = mix(col, "#f0ebe0", spot * p.t.smoothstep(0.9, 0.92) * p.t.smoothstep(0.98, 0.96))
material(relief=0.03, tile_size=0.15, base=surface(albedo=col * (0.72 + 0.32 * p.barb), roughness=0.8, height=p.height + 0.035 * p.barb))
