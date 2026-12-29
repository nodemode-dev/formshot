# Peanut wood, 12 cm across: fossil driftwood bored by shipworms: creamy oval peanuts of filled tunnels in dark brown grain

nuts = 0.75        # how many tunnels
@pixel(units=7, out="z id along")
def nut(x, y):
    best, who, al = 9, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 14) % 7, (j + 14) % 7
            me = 1 + u + 7 * v
            px, py = x - i - 0.5 - 0.85 * (rnd(u, v, 1185) - 0.5), y - j - 0.5 - 0.85 * (rnd(u, v, 1186) - 0.5)
            an = 0.9 * (rnd(u, v, 1181) - 0.5)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            l = 0.12 + 0.38 * rnd(u, v, 1182) ** 1.6
            wd = (0.13 + 0.13 * rnd(u, v, 1183)) * (1 - 0.35 * qx / (l + 0.1))
            z = pow(pow(abs(qx) / (l + 0.12), 2.3) + pow(abs(qy) / wd, 2.3), 0.435) + 0.12 * fbm(x, y, 0.35, 0.35, 1184, 3)
            if z < best:
                best, who, al = z, me, qx
    return best, who, al
n = nut()
own = tile_random(n.id, seed=1189).value
on = (1 - n.z).smoothstep(0, 0.05) * (nuts + 0.05 > tile_random(n.id, seed=1190).value)
hem = (1.22 - n.z).smoothstep(0, 0.1) * (1 - on)
grain_ = warp(aniso_noise(scale=(5, 90), octaves=4, gain=0.65, seed=1191), amount=0.03, freq=3, octaves=3, seed=1192)
cloud = fbm(freq=8, octaves=6, gain=0.6, seed=1193)
d = fine_detail(size=0.02, specks=0.35, pits=0.06, seed=1194)
wood = ramp(grain_, [(0.2, "#2b201c"), (0.45, "#4c362b"), (0.65, "#6e4e38"), (0.85, "#33272a")])
cream = mix("#d9c8a8", "#efe6d2", 0.6 * own + 0.4 * cloud)
cream = mix(cream, "#a98a63", 0.45 * (0.5 + 0.5 * sin(n.z * 14 + 8 * cloud)) * (own > 0.5))
stone = mix(mix(wood, "#231a18", 0.6 * hem), cream, on) * (0.7 + 0.6 * d.tone)
material(relief=0.0005, tile_size=0.12, base=surface(albedo=stone, roughness=0.11 + 0.1 * d.tone, height=0.5 + 0.08 * d.height + 0.02 * on))
