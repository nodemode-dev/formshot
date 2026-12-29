# Orthoceras marble, 60 cm across: black polished stone with long white cones of straight nautiluses, cut to show their rooms and tube

cones = 0.75       # how many cones
@pixel(units=5, out="wall room id")
def cone(x, y):
    wl, rm, who, top = 0, 0, 0, -1
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 10) % 5, (j + 10) % 5
            me = 1 + u + 5 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 1047) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 1048) - 0.5)
            l, pr = 0.5 + 0.45 * rnd(u, v, 1041), rnd(u, v, 1042)
            an = 0.5 + 0.7 * rnd(u, v, 1043) + 3.1416 * (rnd(u, v, 1044) > 0.7)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            s = (qx + l) / (2 * l)
            w = (0.02 + 0.15 * s) * (0.7 + 0.7 * rnd(u, v, 1045))
            if s > 0 and s < 1 and abs(qy) < w and pr > top:
                q = log(0.25 + s) * 11 + 0.55 * (1 - (qy / w) ** 2)
                c = abs(q - floor(q) - 0.5) * 2
                wl = max(smoothstep(abs(qy) / w, 0.8, 0.9), smoothstep(c, 0.8, 0.92) * (s < 0.8))
                wl = max(wl, smoothstep(abs(abs(qy - 0.1 * w) - 0.13 * w), 0.035 * w + 0.004, 0) * (s < 0.8))
                rm, who, top = 0.3 + 0.7 * rnd(floor(q) + 40, me, 1046), me, pr
    return wl, rm, who
c = cone()
on = (c.id > 0) * (cones + 0.05 > tile_random(c.id, seed=1051).value)
hair = fractures(mode="network", scale=5, width=0.0018, wiggle=0.6, branches=0.5, rough=0.2, seed=1052).depth
bits = scatter(count=500, shape="line", size=0.01, scale=(0.3, 1), aspect=0.18, seed=1053)
cloud = fbm(freq=5, octaves=7, gain=0.62, seed=1054)
d = fine_detail(size=0.015, specks=0.35, pits=0.05, seed=1055)
black = mix(mix("#212123", "#37363a", cloud), "#8a8782", 0.4 * bits + 0.45 * hair)
fill = mix("#4a4745", "#b7b1a6", c.room * (0.5 + cloud)) 
body = mix(fill, "#ebe5d8", c.wall)
stone = mix(black, body, on * 0.95) * (0.66 + 0.68 * d.tone)
material(relief=0.0005, tile_size=0.6, base=surface(albedo=stone, roughness=0.09 + 0.09 * d.tone, height=0.5 + 0.1 * d.height + 0.02 * on))
