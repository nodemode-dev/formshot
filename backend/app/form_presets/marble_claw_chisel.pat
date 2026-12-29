# Claw-chiselled marble, 40 cm across: unfinished sculptor marble: sweeps of the toothed chisel laid over each other in every direction

bite = 0.55        # depth of the teeth
@pixel(units=5, out="line who edge")
def claw(x, y):
    top, ln, me2, ed = -1, 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 10) % 5, (j + 10) % 5
            me = 1 + u + 5 * v
            px, py = x - i - 0.5 - 0.9 * (rnd(u, v, 1456) - 0.5), y - j - 0.5 - 0.9 * (rnd(u, v, 1457) - 0.5)
            an = 6.2832 * rnd(u, v, 1458)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            pr = rnd(u, v, 1451)
            l, w = 0.95, 0.52
            cy = qy + 0.35 * (rnd(u, v, 1452) - 0.5) * qx * qx
            if abs(qx) < l and abs(cy) < w and pr > top:
                s = cy / 0.075 + 0.3 * noise(qx * 2 + me * 3, qy, 1, 1, 1453)
                f = abs(s - floor(s) - 0.5) * 2
                k = floor(s) + 40
                ln = (1 - f * f) * (0.6 + 0.4 * rnd(k, me, 1454)) * smoothstep(noise(qx * 1.0 + k * 1.7, me * 2.1, 0.7, 1, 1455), -0.75, -0.3)
                me2, top, ed = me, pr, smoothstep(w - abs(cy), 0.1, 0)
    return ln, me2, ed
c = claw()
own = tile_random(c.who, seed=1460).value
d = fine_detail(size=0.02, specks=0.25, pits=0.06, seed=1461)
rock_ = palette(colors=[(0, "#d9d5cc"), (0.5, "#e6e2d9"), (0.8, "#c9c4b9"), (0.95, "#d3c2a4")], size=0.2, seed=1462) * (0.76 + 0.48 * d.tone)
sugar = fbm(freq=100, octaves=4, gain=0.85, seed=1463)
swell = fbm(freq=2, octaves=4, seed=1464)
stone = mix(rock_, "#b5aea1", 0.35 * c.line * bite) * (0.9 + 0.2 * sugar)
material(relief=0.02, tile_size=0.4, base=surface(albedo=stone, roughness=0.6 + 0.16 * d.tone, height=0.4 + 0.5 * swell + 0.14 * own - bite * 0.42 * c.line + 0.04 * sugar + 0.04 * d.height))
