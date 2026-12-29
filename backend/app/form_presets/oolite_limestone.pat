# Oolite, 3 cm across: tiny round egg grains of cream lime packed like roe, each cut to show its rings, clear spar between

rings_ = 4         # rings in a grain (2 to 8)
hollow = 0.3       # grains whose middle has gone
@pixel(units=11, out="z id")
def eggs(x, y):
    best, who = 9, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 22) % 11, (j + 22) % 11
            me = 1 + u + 11 * v
            px, py = x - i - 0.5 - 0.7 * (rnd(u, v, 224) - 0.5), y - j - 0.5 - 0.7 * (rnd(u, v, 225) - 0.5)
            an = 6.2832 * rnd(u, v, 226)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            z = (hypot(qx, qy * (1 + 0.25 * rnd(u, v, 221))) + 0.02 * fbm(x, y, 0.3, 0.3, 222, 3)) / (0.5 + 0.2 * rnd(u, v, 223))
            if z < best:
                best, who = z, me
    return best, who
e = eggs()
d = fine_detail(size=0.03, specks=0.4, pits=0.15, seed=227)
own = tile_random(e.id, seed=228).value
ring = 0.5 + 0.5 * sin(6.2832 * rings_ * e.z + 6 * own)
egg = (1 - e.z).smoothstep(0, 0.05)
core = (0.38 + 0.2 * own - e.z).smoothstep(0, 0.06)
gone = (hollow - tile_random(e.id, seed=229).value).smoothstep(0, 0.02) * (0.62 - e.z).smoothstep(0, 0.08)
cream = mix(mix("#c9ae83", "#e6d3ae", own), "#b08f62", 0.45 * ring + 0.35 * core)
stone = mix(mix("#b9b3a5", "#d8d3c6", d.tint), cream, egg) * (0.65 + 0.7 * d.tone)
stone = mix(stone, "#7a6243", gone * 0.75)
dome = (1 - e.z * e.z).clamp().pow(0.5)
material(relief=0.02, tile_size=0.03, base=surface(albedo=stone, roughness=0.6 + 0.15 * d.tone, height=0.3 + 0.4 * dome * egg + 0.05 * ring * egg - 0.5 * gone + 0.06 * d.height))
