# Puddingstone, 40 cm across: round flint pebbles in red, honey, grey and black with darker rinds, cemented in hard pale sand

rinds = 0.6        # dark rinds round the pebbles
@pixel(units=7, out="z id")
def plums(x, y):
    best, who = 9, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 14) % 7, (j + 14) % 7
            me = 1 + u + 7 * v
            px, py = x - i - 0.5 - 0.75 * (rnd(u, v, 314) - 0.5), y - j - 0.5 - 0.75 * (rnd(u, v, 315) - 0.5)
            an = 6.2832 * rnd(u, v, 316)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            k = 0.3 + 0.3 * rnd(u, v, 311)
            z = pow(pow(abs(qx) / k, 2.4) + pow(abs(qy) / (k * (0.62 + 0.3 * rnd(u, v, 312))), 2.4), 0.4167) + 0.07 * fbm(x, y, 0.5, 0.5, 313, 3)
            if z < best:
                best, who = z, me
    return best, who
p = plums()
small = worley(scale=30, bend=0.25, seed=317)
own, two = tile_random(p.id, seed=318).value, tile_random(p.id, seed=319).value
d = fine_detail(size=0.018, specks=0.5, pits=0.08, seed=320)
cloud = fbm(freq=14, octaves=5, gain=0.6, seed=321)
peb = (1 - p.z).smoothstep(0, 0.04)
hue = ramp(own, [(0, "#9c4a30"), (0.2, "#c08a4a"), (0.4, "#7c7872"), (0.55, "#5b2f27"), (0.68, "#d0b48a"), (0.82, "#34312f"), (0.92, "#a8a49b")], interpolation="constant")
body = hue * (0.75 + 0.5 * cloud) * (1 - 0.55 * rinds * (p.z - 0.8).smoothstep(0, 0.1))
body = mix(body, "#e4d6bd", 0.35 * (0.5 + 0.5 * sin(p.z * 22 + 9 * cloud)) * (two > 0.55))
chip = (small.border - 0.14).smoothstep(0, 0.03) * (tile_random(small.id, seed=322).value > 0.55)
bed = mix(mix("#c9b795", "#dccfb4", d.tint), ramp(tile_random(small.id, seed=323).value, ["#8d5b3f", "#b8ab98", "#6b6157"]), 0.75 * chip)
stone = mix(bed, body, peb) * (0.62 + 0.76 * d.tone)
material(relief=0.002, tile_size=0.4, base=surface(albedo=stone, roughness=mix(0.34, 0.12, peb) + 0.1 * d.tone, height=0.5 + 0.12 * d.height + 0.14 * peb))
