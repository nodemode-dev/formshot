# Agate slices, 50 cm across: cut agate rounds of many sizes and colours laid side by side in dark resin, with rings, clear hearts and pale rinds

rings_ = 6         # rings in a slice (3 to 10)
@pixel(units=5, out="z id t")
def slice(x, y):
    best, who, tt = 9, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 10) % 5, (j + 10) % 5
            me = 1 + u + 5 * v
            px, py = x - i - 0.5 - 0.42 * (rnd(u, v, 1676) - 0.5), y - j - 0.5 - 0.42 * (rnd(u, v, 1677) - 0.5)
            an = 6.2832 * rnd(u, v, 1678)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            r = hypot(qx, qy * (1 + 0.35 * rnd(u, v, 1671))) + 0.07 * fbm(x + 3 * u, y, 0.7, 0.7, 1672, 2)
            z = r / (0.42 + 0.14 * rnd(u, v, 1673))
            if z < best:
                best, who = z, me
                tt = z + 0.09 * noise(x, y, 0.3, 0.3, 1674) * z + 0.03 * noise(x, y, 0.1, 0.1, 1675)
    return best, who, tt
s = slice()
@pixel(units=32, out="wide thin")
def ring_(x, y, t, who):
    return noise(t * rings_, who * 1.7, 0.8, 1, 1681), noise(t * rings_, who * 2.3, 0.2, 1, 1682)
r = ring_(s.t, s.id)
own = tile_random(s.id, seed=1683).value
on = (1 - s.z).smoothstep(0, 0.02)
rind = (s.z - 0.92).smoothstep(0, 0.03)
heart = (0.2 + 0.2 * tile_random(s.id, seed=1684).value - s.t).smoothstep(0, 0.03)
v = (0.5 + 0.42 * r.wide + 0.2 * r.thin).clamp()
warm = ramp(v, ["#7a3a1f", "#c57a3c", "#eacb98", "#f0e8d8"])
blue = ramp(v, ["#27466e", "#6a93b5", "#c5d6dd", "#eeece6"])
grey = ramp(v, ["#55504c", "#978d84", "#cfc7bb", "#efeae0"])
rose = ramp(v, ["#7b3050", "#bd6f88", "#e7bcc2", "#f0e4e0"])
c = mix(mix(warm, blue, own > 0.4), mix(grey, rose, own > 0.85), own > 0.62)
crys = worley(scale=80, bend=0.2, seed=1685)
c = mix(c, mix("#cfd0d6", "#efeef0", tile_random(crys.id, seed=1686).value), 0.85 * heart)
d = fine_detail(size=0.015, specks=0.2, pits=0.03, seed=1687)
c = mix(c, "#7d6a55", 0.85 * rind)
stone = mix(mix("#232326", "#313136", d.tint), c, on) * (0.76 + 0.48 * d.tone)
material(relief=0.0006, tile_size=0.5, base=surface(albedo=stone, roughness=0.07 + 0.06 * d.tone + 0.25 * rind * on, height=0.5 + 0.05 * d.height), layers=[])
