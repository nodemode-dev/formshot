# Fan-laid setts, 2 m across: small basalt cubes swept in arcs that overlap like scales, sand joints, bright worn crowns
@pixel(units=4, out="height id band")
def fans(x, y):
    top, h, me, bd = -1, 0, 0, 0
    for k in range(3):
        j = floor(y * 2) + k
        off = 0.5 * (abs(j) % 2)
        i = floor(x - off)
        dx, dy = x - i - off - 0.5, y - j * 0.5
        r = hypot(dx, dy)
        if r < 0.7072 and top < 0:
            top = 1
            q = r * 7
            ring = floor(q)
            f = q - ring
            n = max(3, round(3.1416 * (ring + 0.5)))
            a = (atan2(dy, dx) / 3.1416) * n + 0.5 * (ring % 2)
            c = floor(a)
            g = a - c
            fan = (i + 4) % 4 + 4 * ((j + 8) % 8)
            me = 1 + fan * 400 + ring * 30 + (c + 30) % 30
            e = min(min(f, 1 - f), min(g, 1 - g)) - 0.06 + 0.05 * fbm(x, y, 0.05, 0.05, 4)
            h, bd = smoothstep(e, 0, 0.24), ring
    return h, me, bd
s    = fans()
worn = 0.5         # polish on the crowns
r, q = tile_random(s.id, seed=1).value, tile_random(s.id, seed=2).value
d    = fine_detail(size=0.02, specks=0.5, pits=0.3, seed=3)
walk = fbm(freq=3, octaves=6, gain=0.6, seed=5).smoothstep(0.35, 0.65)
face = s.height.smoothstep(0.08, 0.35)
stone = ramp(r, [(0, "#4b4e52"), (0.4, "#63666a"), (0.7, "#7d7e7f"), (0.92, "#85766a")]) * (0.5 + d.tone)
sand = mix("#6d6354", "#9c8f78", d.tint)
material(relief=0.018, tile_size=2.0, base=surface(albedo=mix(sand, stone, face), roughness=mix(0.94, 0.74 - 0.3 * worn * walk, face), height=0.75 * s.height + 0.12 * q * face + 0.08 * d.height))
