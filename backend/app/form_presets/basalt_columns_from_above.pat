# Basalt columns from above, 3.5 m across: causeway of six-sided stone tops at different levels, dished and cracked, rain water in some
@pixel(units=7, out="edge id u v")
def col(x, y):
    X = x + 0.012 * fbm(x, y, 0.3, 0.3, 18, 4)
    Y = y + 0.012 * fbm(x, y, 0.3, 0.3, 19, 4)
    f1, f2, me, uu, vv = 9, 9, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(X) + i, floor(Y) + j
            a, b = gx % 7, gy % 7
            dx = X - gx - 0.5 - 0.42 * (rnd(a, b, 11) - 0.5)
            dy = Y - gy - 0.5 - 0.42 * (rnd(a, b, 12) - 0.5)
            d = hypot(dx, 1.0 * dy)
            if d < f1:
                t = 6.283 * rnd(a, b, 13)
                f2, f1, me = f1, d, 1 + a + b * 7
                uu, vv = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            elif d < f2:
                f2 = d
    return f2 - f1, me, uu, vv
steps = 0.6        # how different the heights are
c    = col()
r, k = tile_random(c.id, seed=21).value, tile_random(c.id, seed=22).value
gap  = c.edge.smoothstep(0.02, 0.055)
round_ = c.edge.smoothstep(0.02, 0.22).pow(0.5)
dish = c.edge.smoothstep(0.2, 0.75) * (k - 0.45)
d    = fine_detail(id=c.id, size=0.03, specks=0.45, pits=0.45, cracks=0.3, seed=23)
crk  = fractures(mode="network", scale=19, width=0.0016, wiggle=0.3, seed=24).depth * (0.4 - r).smoothstep(0, 0.05)
wat  = (dish * 2 - 0.35 + 0.1 * (d.tone - 0.5)).smoothstep(0, 0.06)
li   = colonies(size=0.03, levels=3, amount=0.35, form="rosette", texture="cracked", seed=25)
st   = palette(id=c.id, colors=[(0, "#56585a"), (0.5, "#696a69"), (0.8, "#7b756b"), (1, "#484a4d")], size=0.1, seed=26) * (0.5 + d.tone)
st   = mix(mix(st, "#b0ad98", li.mask * 0.65), "#3f4a50", wat * 0.7)
st   = mix(st, "#8c6b45", (k - 0.8).smoothstep(0, 0.05) * 0.35)
h    = (0.45 + 0.75 * steps * (r - 0.5) + 0.12 * round_ - 0.2 * dish * (1 - wat) + 0.04 * d.height - 0.05 * crk) * gap
material(relief=0.12, tile_size=3.5, base=surface(albedo=mix("#26272a", st, gap), roughness=mix(0.85, 0.06, wat), height=h))
