# Wood-block street, 1.1 m across: end-grain timber blocks laid like bricks and soaked in tar, rings and splits, polished by hooves and wheels
tar = 0.55         # tar on the blocks
worn = 0.5         # rounded and dished
@pixel(units=12, out="e id u v")
def lay(x, y):
    j = floor(y / 1.5)
    u = (x + 1.5 * (j % 2)) % 12
    i = floor(u / 3)
    a, b = u - 3 * i, y - 1.5 * j
    return min(min(a, 3 - a), min(b, 1.5 - b)) + 0.02 * fbm(x, y, 0.4, 0.4, 5), 1 + i + 4 * j, a, b
w    = lay()
own  = tile_random(w.id, seed=1881).value
o2   = tile_random(w.id, seed=1882).value
@pixel(units=12, out="ring crack")
def grain(x, y, id, u, v):
    cx, cy = 1.5 + 5 * (rnd(id, 1, 3) - 0.5), 0.75 + 4 * (rnd(id, 2, 3) - 0.5)
    dx, dy = u - cx, v - cy
    r = hypot(dx, dy) + 0.05 * fbm(x, y, 0.8, 0.8, 7, 4)
    a = atan2(dy, dx)
    c = 0
    for k in range(4):
        t = 6.2831853 * (k + rnd(id, k, 5)) / 4 + 0.08 * fbm(x, y, 0.3, 0.3, 11, 4)
        g = abs(a - t + 6.2831853 * round((t - a) / 6.2831853)) * r
        c = max(c, smoothstep(g, 0.035, 0.006) * (rnd(id, k, 6) < 0.6))
    return 0.5 + 0.5 * sin(r * (32 + 26 * rnd(id, 3, 3))), c
g    = grain(id=w.id, u=w.u, v=w.v)
d    = fine_detail(id=w.id, size=0.03, specks=0.4, pits=0.4, seed=1883)
soft = fbm(freq=5, octaves=9, gain=0.68, seed=1884)
face = w.e.smoothstep(0.03, 0.07)
wood = ramp(own, ["#5f4d3d", "#75614d", "#4d4036", "#857361"]) * (0.55 + 0.3 * g.ring + 0.5 * d.tone)
wood = mix(wood, "#272320", 0.85 * g.crack)
wood = mix(wood, "#2b2725" * (0.6 + 0.8 * d.tone), (tar * (0.3 + 1.4 * (soft - 0.2))).clamp(0, 0.85))
grit = fine_detail(size=0.01, specks=0.8, pits=0.4, seed=1885)
wall = mix("#3a342e" * (0.4 + 1.2 * grit.tone), wood, face)
material(relief=0.02, tile_size=1.1, base=surface(albedo=wall, roughness=mix(0.95, 0.62 + 0.2 * soft, face), height=mix(0.15 + 0.12 * grit.tone, 0.5 + 0.18 * o2 + 0.35 * w.e.smoothstep(0, 0.1 + 0.6 * worn) + 0.06 * g.ring - 0.25 * g.crack + 0.05 * d.height, face)))
