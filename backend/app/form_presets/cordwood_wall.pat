# Cordwood wall, 1.2 m across: round and split log ends laid like bottles in lime mortar, rings, radial cracks and grey sawn faces
grey = 0.4         # how silver the wood has turned
cracks = 0.6       # drying cracks
@pixel(units=12, out="id edge r a")
def logs(x, y):
    best, me, rr, an = -9, 0, 0, 0
    for k in range(9):
        i, j = floor(x / 1.5) + k % 3 - 1, floor(y / 1.5) + floor(k / 3) - 1
        ii, jj = (i + 8) % 8, (j + 8) % 8
        cx, cy = 1.5 * (i + 0.5 + 0.28 * (rnd(ii, jj, 1) - 0.5) + 0.0), 1.5 * (j + 0.5 + 0.28 * (rnd(ii, jj, 2) - 0.5))
        dx, dy = x - cx, y - cy
        r = 0.74 - 0.2 * rnd(ii, jj, 3)
        a = atan2(dy, dx)
        d = r * (1 + 0.05 * sin(2 * a + 6 * rnd(ii, jj, 6)) + 0.03 * sin(5 * a + 9 * rnd(ii, jj, 7))) - hypot(dx, dy)
        if rnd(ii, jj, 4) > 0.72:
            t = 6.2831853 * rnd(ii, jj, 5)
            d = min(d + 0.12, 0.30 - (dx * cos(t) + dy * sin(t)))
        if d > best:
            best, me, rr, an = d, 1 + ii + 8 * jj, hypot(dx + 0.1 * (rnd(ii, jj, 8) - 0.5), dy), a
    return (best > 0) * me, best, rr, an
w    = logs()
d    = fine_detail(id=w.id, size=0.03, specks=0.3, pits=0.2, seed=853)
own  = tile_random(w.id, seed=854).value
@pixel(units=12, out="ring split")
def face(x, y, id, r, a, own):
    q = r + 0.03 * fbm(x, y, 0.7, 0.7, 5, 4)
    c = 0
    for k in range(5):
        t = 6.2831853 * rnd(id, k, 21)
        g = a - t + 0.12 * fbm(x, y, 0.3, 0.3, 30 + k, 4)
        g = abs(g - 6.2831853 * round(g / 6.2831853)) * r
        c = max(c, (rnd(id, k, 22) < 0.65) * smoothstep(g, 0.022 * smoothstep(r, 0.05, 0.4) + 0.004, 0) * smoothstep(r, 0.02, 0.08))
    return 0.5 + 0.5 * sin(q * (60 + 45 * own)), c
g    = face(id=w.id, r=w.r, a=w.a, own=own)
on   = w.edge.smoothstep(-0.005, 0.012)
bark = w.edge.smoothstep(0.055, 0.035)
split = g.split * cracks
wood = ramp(own, ["#b08c5a", "#c4a26e", "#96734a", "#a5653f"]) * (0.62 + 0.25 * g.ring + 0.5 * (d.tone - 0.3))
wood = mix(wood, "#9b958a" * (0.55 + 0.3 * g.ring + 0.5 * d.tone), grey) 
wood = mix(mix(wood, "#4a3a2c" * (0.5 + d.tone), bark), "#2a211a", 0.9 * split)
e    = fine_detail(size=0.02, specks=0.6, pits=0.5, seed=855)
lime = mix("#b3a88f", "#cfc5ae", e.tint) * (0.5 + e.tone)
wall = mix(lime, wood, on)
material(relief=0.03, tile_size=1.2, base=surface(albedo=wall, roughness=mix(0.94, 0.84, on), height=mix(0.35 + 0.25 * fbm(freq=14, octaves=6, seed=856) + 0.12 * e.height, 0.75 + 0.35 * own + 0.05 * g.ring - 0.6 * split - 0.08 * bark + 0.05 * d.height, on)))
