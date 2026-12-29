# Petoskey stone, 10 cm across: polished fossil coral: grey six-sided cells, each with a dark eye and fine rays running to its pale walls

rays = 0.6         # how clear the rays are
@pixel(units=8, out="edge id z ray")
def coral(x, y):
    f1, f2, who, ax, ay = 9, 9, 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 16) % 8, (j + 16) % 8
            me = 1 + u + 8 * v
            px, py = x - i - 0.5 - 0.55 * (rnd(u, v, 1063) - 0.5), y - j - 0.5 - 0.55 * (rnd(u, v, 1064) - 0.5)
            w = hypot(px, py) - 0.12 * rnd(u, v, 1061)
            if w < f1:
                f2, f1, who, ax, ay = f1, w, me, px, py
            elif w < f2:
                f2 = w
    th = atan2(ay, ax)
    n = 26 + 0 * who
    r = 0.5 + 0.5 * sin(th * n + 3 * noise(x, y, 0.4, 0.4, 1062))
    return f2 - f1, who, hypot(ax, ay), r
c = coral()
own = tile_random(c.id, seed=1067).value
wall = (0.13 - c.edge).smoothstep(0, 0.07)
line = (0.035 - c.edge).smoothstep(0, 0.02)
eye = (0.16 + 0.05 * own - c.z).smoothstep(0, 0.06)
ray = c.ray.smoothstep(0.3, 0.75) * rays * (c.z - 0.1).smoothstep(0, 0.1)
cloud = fbm(freq=5, octaves=7, gain=0.6, seed=1068)
d = fine_detail(size=0.02, specks=0.45, pits=0.08, seed=1069)
body = mix(mix("#857b6f", "#a39a8c", own), "#c9c0b0", ray)
stone = mix(body, "#ddd6c8", wall)
stone = mix(mix(stone, "#8a8072", 0.8 * line), "#3f3a36", 0.9 * eye) * (0.85 + 0.3 * cloud) * (0.68 + 0.64 * d.tone)
material(relief=0.0006, tile_size=0.1, base=surface(albedo=stone, roughness=0.12 + 0.1 * d.tone, height=0.5 + 0.1 * d.height + 0.04 * wall))
