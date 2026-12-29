# Cast manhole cover, 80 cm across: ring of raised blocks around a star, bright on top, road dirt packed low, set in tar
@pixel(units=1, out="height in_ frame")
def cover(x, y):
    px, py = x - 0.5, y - 0.5
    r, a = hypot(px, py), atan2(py, px) / 6.2832
    if r > 0.46:
        return 0.4, 0, 0
    if r > 0.425:
        return 0.75 * smoothstep(min(r - 0.425, 0.46 - r), 0, 0.006), 1, 1
    if r > 0.415:
        return 0.05, 1, 0
    h = 0.35
    if r > 0.385:
        h = 0.35 + 0.5 * smoothstep(min(r - 0.385, 0.415 - r), 0, 0.005)
    for lo, hi, n in ((0.3, 0.37, 32), (0.21, 0.285, 24), (0.125, 0.195, 16)):
        if r > lo and r < hi:
            f = a * n - floor(a * n)
            e = min(min(r - lo, hi - r), min(f, 1 - f) * r * 6.2832 / n - 0.004)
            h = 0.35 + 0.5 * smoothstep(e, 0, 0.005)
    star = 0.075 + 0.03 * cos(6.2832 * a * 6) - r
    h = max(h, 0.35 + 0.5 * smoothstep(star, 0, 0.006))
    hole = min(hypot(abs(px) - 0.345, py), 9)
    if hole < 0.013:
        h = 0
    return h, 1, 0
c    = cover()
shine = 0.6        # bright wear from tyres
g    = aggregate(size=0.014, smallest=0.004, amount=0.9, seed=1)
d    = fine_detail(size=0.02, specks=0.35, pits=0.35, seed=2)
soft = fbm(freq=6, octaves=8, gain=0.68, seed=3)
top  = c.height.smoothstep(0.7, 0.84) * c.in_
wear = (top * (soft + 0.5 * shine)).smoothstep(0.55, 0.75).threshold(0.5)
iron = mix("#4b3a30", "#7a5a45", 0.5 * soft + 0.5 * d.tone)
dirt = mix("#4f463b", "#7d7262", d.tone)
low  = c.height.smoothstep(0.6, 0.35) * soft.smoothstep(0.3, 0.6)
road = mix("#38373a", "#77736f", g.height * (0.4 + d.tone))
col  = mix(road, mix(mix(iron, dirt, low), mix("#8f8f90", "#bdbdbc", d.tone), wear), c.in_)
material(relief=0.018, tile_size=0.8, base=surface(albedo=col, metallic=wear * c.in_.threshold(0.5), roughness=mix(0.92, 0.72 - 0.36 * wear, c.in_), height=mix(0.5 + 0.3 * g.height, 0.9 * c.height + 0.05 * d.height, c.in_)))
