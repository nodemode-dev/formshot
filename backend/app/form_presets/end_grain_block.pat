# End-grain butcher block, 60 cm across: sawn log ends glued side by side, every ring showing, knife cuts and an oily centre
cuts = 0.4         # knife marks
@pixel(units=9, out="height id ring ray")
def ends(x, y):
    j = floor(y)
    off = 0.5 * (j % 2)
    i = floor(x + off)
    a, b = x + off - i, y - j
    me = 1 + (i % 9) + 9 * j
    e = min(min(a, 1 - a), min(b, 1 - b))
    cx, cy = -0.6 + 2.2 * rnd(me, 1, 2), -1.2 - 1.6 * rnd(me, 2, 2)
    if rnd(me, 3, 2) > 0.5:
        cy = 1 - cy
    px, py = a - cx, b - cy
    r = hypot(px, py) + 0.03 * fbm(x, y, 0.5, 0.5, 4)
    return smoothstep(e, 0.004, 0.02), me, r * (9 + 7 * rnd(me, 4, 2)), atan2(py, px)
b    = ends()
r    = tile_random(b.id, seed=2).value
year = b.ring.fract()
late = year.smoothstep(0.35, 0.95) * (1 - year.smoothstep(0.95, 1))
pore = scatter(count=9000, size=0.0014, scale=(0.5, 1), evenness=0.3, seed=3)
d    = fine_detail(id=b.id, size=0.02, specks=0.3, pits=0.2, cracks=0.2, seed=4)
wood = mix("#c79a63", "#8a5a30", late * 0.8) * (0.72 + 0.4 * r) * (0.65 + 0.7 * d.tone)
wood = mix(wood, "#4a2c16", pore * 0.4)
knife = scratches(count=int(500 * cuts), length=(0.05, 0.3), width=0.0009, angle_spread=180, curve=0.05, breakup=0.2, seed=5)
oil  = fbm(freq=3, octaves=6, gain=0.6, seed=6).smoothstep(0.35, 0.65)
material(relief=0.0018, tile_size=0.6, base=surface(albedo=mix("#3a2412", wood * (1.12 - 0.25 * oil) + 0.05 * knife, b.height), roughness=0.62 - 0.2 * oil + 0.1 * knife, height=0.75 * b.height + 0.1 * r + 0.1 * d.height - 0.18 * knife - 0.05 * pore))
