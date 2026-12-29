# Pyrite cubes, 10 cm across: pale brass cubes grown into each other at odd angles, each face finely ruled, in grey-white marl

crowd = 0.75       # how many cubes there are
@pixel(units=7, out="high id face p q")
def cube(x, y):
    best, who, fc, pp, qq = -9, 0, 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 14) % 7, (j + 14) % 7
            if rnd(u, v, 3335) < 0.9:
                me = 1 + u + 7 * v
                px, py = x - i - 0.5 - 0.7 * (rnd(u, v, 3332) - 0.5), y - j - 0.5 - 0.7 * (rnd(u, v, 3333) - 0.5)
                a, b, c = 6.2832 * rnd(u, v, 3331), 0.12 + 0.5 * rnd(u, v, 3337), 0.3 + 0.97 * rnd(u, v, 3338)
                ca, sa, cb, sb, cc, sc = cos(a), sin(a), cos(b), sin(b), cos(c), sin(c)
                hw = 0.2 + 0.3 * rnd(u, v, 3339)
                ux, uy, uz = ca * cc - sa * cb * sc, sa * cc + ca * cb * sc, max(sb * sc, 0.03)
                vx, vy, vz = 0 - ca * sc - sa * cb * cc, ca * cb * cc - sa * sc, max(sb * cc, 0.03)
                wx, wy, wz = sa * sb, 0 - ca * sb, cb
                zu, zv, zw = (hw - ux * px - uy * py) / uz, (hw - vx * px - vy * py) / vz, (hw - wx * px - wy * py) / wz
                z = min(zu, min(zv, zw))
                zb = max(zu - 2 * hw / uz, max(zv - 2 * hw / vz, zw - 2 * hw / wz))
                up = z + 0.25 * rnd(u, v, 3340)
                if up > best and z > zb:
                    best, who = up, me
                    du, dv, dw = ux * px + uy * py + uz * z, vx * px + vy * py + vz * z, wx * px + wy * py + wz * z
                    if z == zu:
                        fc, pp, qq = 1, dv / hw, dw / hw
                    elif z == zv:
                        fc, pp, qq = 2, du / hw, dw / hw
                    else:
                        fc, pp, qq = 3, du / hw, dv / hw
    return best, who, fc, pp, qq
c = cube()
own = tile_random(c.id, seed=3345).value
@pixel(units=7, out="rule v")
def ruled(x, y, p, q, fc, who):
    s = p if fc == 1 else (q if fc == 2 else p)
    return 0.5 + 0.5 * noise(s * 12, who * 1.0, 0.9, 1, 3346), rnd(who, fc, 3347)
r = ruled(c.p, c.q, c.face, c.id)
bed = 0.14 * fbm(freq=10, octaves=8, gain=0.66, seed=3348) + 0.26 - 0.4 * crowd
d = fine_detail(size=0.02, specks=0.4, pits=0.1, seed=3349)
on = (c.high - bed).smoothstep(0, 0.02)
gold = mix("#c9ab66", "#ecd9a0", 0.5 * r.v + 0.5 * own) * (0.94 + 0.09 * r.rule)
gold = mix(gold, "#c08a4a", 0.35 * fbm(freq=7, octaves=6, seed=3350).smoothstep(0.55, 0.7))
marl = mix("#a9a59a", "#cdc9bd", d.tint) * (0.62 + 0.76 * d.tone)
stone = mix(marl, gold, on)
material(relief=0.16, tile_size=0.1, base=surface(albedo=stone, roughness=mix(0.86, 0.2 + 0.12 * r.rule + 0.06 * d.tone, on), height=max(bed + 0.04 * d.height, c.high + 0.005 * r.rule), metallic=on))
