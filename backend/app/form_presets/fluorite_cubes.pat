# Fluorite cubes, 8 cm across: glassy cubes standing on their corners and growing through each other, violet at the edges and sea green inside

violet = 0.55      # violet against green
@pixel(units=5, out="high id face p q")
def cube(x, y):
    best, who, fc, pp, qq = -9, 0, 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 10) % 5, (j + 10) % 5
            me = 1 + u + 5 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 3472) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 3473) - 0.5)
            a, b, c = 0.5 + 0.35 * (rnd(u, v, 3471) - 0.5), 0.72 + 0.28 * rnd(u, v, 3477), 0.6 + 0.37 * rnd(u, v, 3478)
            ca, sa, cb, sb, cc, sc = cos(a), sin(a), cos(b), sin(b), cos(c), sin(c)
            hw = 0.38 + 0.28 * rnd(u, v, 3479)
            ux, uy, uz = ca * cc - sa * cb * sc, sa * cc + ca * cb * sc, max(sb * sc, 0.03)
            vx, vy, vz = 0 - ca * sc - sa * cb * cc, ca * cb * cc - sa * sc, max(sb * cc, 0.03)
            wx, wy, wz = sa * sb, 0 - ca * sb, cb
            zu, zv, zw = (hw - ux * px - uy * py) / uz, (hw - vx * px - vy * py) / vz, (hw - wx * px - wy * py) / wz
            z = min(zu, min(zv, zw))
            zb = max(zu - 2 * hw / uz, max(zv - 2 * hw / vz, zw - 2 * hw / wz))
            up = z + 0.6 * rnd(u, v, 3480)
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
own = tile_random(c.id, seed=3485).value
d = fine_detail(size=0.025, specks=0.15, pits=0.02, seed=3486)
druse = worley(scale=30, seed=3489)
low_ = 0.05 + 0.3 * (1 - druse.f1)
bare = (low_ - c.high).smoothstep(0, 0.01)
depth_ = max(abs(c.p), abs(c.q)).clamp()
zone = 0.5 + 0.5 * sin(6.2832 * (depth_ * 4.2 + own))
veil = fbm(freq=6, octaves=7, gain=0.6, seed=3487)
side = ramp(c.face / 3 - 0.2, [(0.1, "#8a8a8a"), (0.45, "#c4c4c4"), (0.8, "#f0f0f0")])
green = mix("#3f9d88", "#a5dcc4", (veil + 0.25 * zone).clamp())
purp = mix("#56398f", "#a98bd6", (veil + 0.3 * zone).clamp())
stone = mix(green, purp, (depth_.smoothstep(0.35, 0.95) * (0.3 + 1.2 * violet) + 0.5 * (own - 0.5) * violet).clamp())
stone = stone * (0.55 + 0.5 * side) + "#d8e4ea" * 0.12 * depth_.smoothstep(0.93, 1)
stone = mix(stone, mix("#4a3a78", "#b7a3d8", (1.1 - druse.f1 * 1.3).clamp()), bare) * (0.86 + 0.28 * d.tone)
material(relief=0.2, tile_size=0.08, base=surface(albedo=stone, roughness=0.06 + 0.06 * veil, height=0.05 + 0.6 * max(c.high, low_) + 0.006 * zone + 0.006 * d.height))
