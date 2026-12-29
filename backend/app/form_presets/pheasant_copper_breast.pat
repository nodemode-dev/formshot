# Pheasant breast feathers, 15 cm across: burnished copper scallops edged in black with a violet flush
sheen = 0.6        # burnished sheen
@pixel(units=8, out="height id a t e barb")
def plumes(x, y):
    best, me, aa, tt, ee, bb = 0, 0, 0, 0, 0, 0
    for k in range(4):
        j = floor(y / 0.8) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 8, j % 10
            dx = x - i - 0.5 - 0.5 * (j % 2) - 0.12 * (rnd(u, v, 841) - 0.5)
            t = (y / 0.8 - j - 0.12 * rnd(u, v, 842)) / 2.0
            dx -= 0.0 * (rnd(u, v, 843) - 0.5) * t
            if t > 0 and t < 1:
                w = 0.65 * (1 - t ** 2.6) ** 0.5 * smoothstep(t, -0.2, 0.5)
                e = w - abs(dx) - 0.02 * (0.5 + 0.5 * noise(dx, (t * 1.6 - 0.7 * abs(dx)), 0.05, 0.3, 846 + u + 8 * v)) * smoothstep(t, 0.3, 0.9)
                if e > 0:
                    z = 0.1 + 0.5 * t + 0.1 * smoothstep(e, 0, 0.14) + 0.1 * (1 - abs(dx) / w) + 0.08 * rnd(u, v, 844)
                    if z > best:
                        best, me, aa, tt, ee = z, 1 + u + 8 * v, dx / w, t, e
                        bb = 0.5 + 0.5 * sin(38 * (t * 1.6 - 0.7 * abs(dx)) + 2 * noise(dx, t, 0.2, 0.2, 845 + u + 8 * v))
    return best, me, aa, tt, ee, bb

p    = plumes()
r    = tile_random(p.id, seed=851).value
edge = (0.085 - p.e).smoothstep(0, 0.03) * p.t.smoothstep(0.35, 0.6)
nick = (0.09 - abs(p.a)).smoothstep(0, 0.05) * p.t.smoothstep(0.84, 0.9)
fire = ramp(0.55 * p.t + 0.25 * r + 0.25 * p.barb, [(0.15, "#5b2a14"), (0.5, "#a3511f"), (0.75, "#d98a3a"), (1, "#f0b866")])
col  = mix(fire, "#8b3a62", (0.24 - p.e).smoothstep(0, 0.14) * p.t.smoothstep(0.4, 0.8) * 0.6)
col  = mix(col, "#241f2a", max(edge, nick))
material(relief=0.03, tile_size=0.15, base=surface(albedo=col * (0.7 + 0.35 * p.barb), roughness=0.62 - 0.4 * sheen * p.barb, height=p.height + 0.03 * p.barb))
