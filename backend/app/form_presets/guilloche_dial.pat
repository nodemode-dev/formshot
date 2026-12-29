# Engine-turned nickel, 12 cm across: overlapping circles of fine rings, row on row, swirl over swirl
@pixel(units=8, out="ring id edge")
def turned(x, y):
    top, me, rr, ee = -1, 0, 0, 0
    h = 0.8
    for k in range(4):
        j = floor(y / h) + 2 - k
        off = 0.5 * (abs(j) % 2)
        for m in range(4):
            i = floor(x / h - off) + 2 - m
            dx, dy = x - (i + off) * h, y - j * h
            r = hypot(dx, dy)
            if r < 0.62 and top < 0:
                top, me, rr, ee = 1, 1 + (i + 10) % 10 + 10 * ((j + 10) % 10), r, 0.62 - r
    return rr, me, ee
t    = turned()
depth = 0.5        # depth of the cut rings
line = 0.5 + 0.5 * sin(t.ring * 6.2832 * 11)
r    = tile_random(t.id, seed=2).value
fine = fbm(freq=60, octaves=4, gain=0.8, seed=3)
lip  = t.edge.smoothstep(0.04, 0.0)
material(relief=0.0012, tile_size=0.12, base=surface(albedo=mix("#b3b0a9", "#dad7cf", 0.55 * line + 0.25 * r + 0.2 * fine), metallic=1, roughness=0.2 + 0.18 * line + 0.05 * fine + 0.1 * lip, height=0.5 + depth * 0.5 * line * (1 - lip) - 0.15 * lip))
