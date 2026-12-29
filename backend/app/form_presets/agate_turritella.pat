# Turritella agate, 10 cm across: brown see-through agate packed with cut snail spires, each a ladder of small round rooms

snails = 0.8       # how many snails lie in it
@pixel(units=6, out="wall room id")
def snail(x, y):
    wl, rm, who, top = 0, 0, 0, -1
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 12) % 6, (j + 12) % 6
            me = 1 + u + 6 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 2165) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 2166) - 0.5)
            an = 6.2832 * rnd(u, v, 2167)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            l, pr = 0.36 + 0.4 * rnd(u, v, 2161), rnd(u, v, 2162)
            s = (qx + l) / (2 * l)
            w = (0.03 + 0.2 * s) * (0.75 + 0.35 * rnd(u, v, 2163))
            if s > 0.02 and s < 1 and pr > top:
                q = log(0.12 + s) * 5.2
                k = floor(q)
                c = abs(q - k - 0.5) * 2
                sd = 1 if qy > 0 else -1
                out_ = w * (0.86 + 0.14 * sqrt(max(1 - c * c, 0)))
                if abs(qy) < out_:
                    ex = c
                    ey = (abs(qy) / w - 0.5) / 0.4
                    r = hypot(ex * 0.95, ey)
                    wl = smoothstep(r, 0.72, 0.9)
                    rm, who, top = rnd(k + 40, me + 9 * (sd + 1), 2164), me, pr
    return wl, rm, who
s = snail()
on = (s.id > 0) * (snails + 0.05 > tile_random(s.id, seed=2169).value)
own = tile_random(s.id, seed=2170).value
d = fine_detail(size=0.02, specks=0.4, pits=0.06, seed=2171)
cloud = fbm(freq=6, octaves=7, gain=0.6, seed=2172)
grit = worley(scale=70, bend=0.5, seed=2173)
bed = mix(mix("#2f211a", "#5d412c", cloud), "#8d6a45", 0.6 * (tile_random(grit.id, seed=2174).value > 0.78))
room = ramp(s.room, ["#3a2519", "#8a5a34", "#c49a66", "#4d4038"])
stone = mix(bed, mix(room, mix("#e4d5b6", "#c9b490", own), s.wall), on) * (0.72 + 0.56 * d.tone)
material(relief=0.0004, tile_size=0.1, base=surface(albedo=stone, roughness=0.09 + 0.08 * d.tone, height=0.5 + 0.06 * d.height))
