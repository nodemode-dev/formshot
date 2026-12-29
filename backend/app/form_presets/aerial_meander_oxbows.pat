# Meandering river, 800 m across: looping brown river with sand bars, cut-off oxbow lakes and curved old banks in a green plain
@pixel(units=4, out="riv bar scar ox")
def loop(x, y):
    X = x + 0.05 * fbm(x, y, 0.6, 0.6, 151, 3)
    Y = y + 0.05 * fbm(x, y, 0.6, 0.6, 152, 3)
    best, sc = 9, 0
    for k in range(1):
        c0 = 2
        ph = 1.1
        for i in range(54):
            y0, y1 = i / 13.5, (i + 1) / 13.5
            A = 0.95 + 0.35 * sin(1.5708 * y0 + 0.6)
            B = 0.95 + 0.35 * sin(1.5708 * y1 + 0.6)
            x0 = c0 + A * sin(3.14159 * y0 * 1.5 + ph) + 0.16 * sin(3.14159 * y0 * 0.5 + 2 * ph)
            x1 = c0 + B * sin(3.14159 * y1 * 1.5 + ph) + 0.16 * sin(3.14159 * y1 * 0.5 + 2 * ph)
            q0, q1 = y0 + -0.16 * sin(2 * (3.14159 * y0 * 1.5 + ph)), y1 + -0.16 * sin(2 * (3.14159 * y1 * 1.5 + ph))
            mx, my = X - 4 * round((X - x0) / 4), Y - 4 * round((Y - q0) / 4)
            d, t = line(mx, my, x0, q0, x1, q1)
            best = min(best, d)
    ox = 9
    for j in range(5):
        cx, cy = 4 * rnd(j, 1, 154), 4 * (j + 0.5) / 5
        dx, dy = X - cx, Y - cy
        dx -= 4 * round(dx / 4)
        dy -= 4 * round(dy / 4)
        r = hypot(dx, dy * 1.25)
        a = atan2(dy, dx) - 6.28 * rnd(j, 2, 154)
        s = 0.2 + 0.12 * rnd(j, 3, 154)
        ox = min(ox, abs(r - s) + 0.25 * smoothstep(cos(a), 0.45, 0.95))
    f = best * 11
    return best, 0.5 + 0.5 * cos(6.28318 * f), smoothstep(best, 0.75, 0.1), ox
t    = loop()
wet  = 0.5         # old channels filled with water
soft = fbm(freq=5, octaves=8, gain=0.66, seed=155)
d    = fine_detail(size=0.012, specks=0.5, pits=0.4, seed=156)
r_   = t.riv.smoothstep(0.085, 0.076)
bar  = (t.riv + 0.12 * (soft - 0.5)).smoothstep(0.15, 0.105) * (1 - r_)
ox_  = (t.ox + 0.04 * (soft - 0.5)).smoothstep(0.045, 0.033) * (1 - r_)
rid  = t.bar * t.scar * (soft - 0.3).smoothstep(0, 0.2)
wood = (soft + 0.18 * rid - 0.6).smoothstep(0, 0.04)
gr   = palette(colors=[(0, "#6f7f45"), (0.4, "#86924f"), (0.75, "#9a9a5c"), (1, "#5d713f")], size=0.1, seed=157) * (0.5 + d.tone)
gr   = mix(mix(gr, "#b2a872", rid * 0.45), mix("#33492d", "#536a3a", d.tint) * (0.6 + 0.8 * d.tone), wood)
col  = mix(mix(gr, "#d2c29a", bar * 0.9), "#4c6a62", ox_ * (0.35 + 0.65 * wet))
col  = mix(col, "#8a7a56", r_)
wat  = max(r_, ox_ * wet)
material(relief=0.005, tile_size=800, base=surface(albedo=col, roughness=mix(0.92, 0.1, wat), height=0.45 + 0.1 * rid + 0.25 * wood * d.tone + 0.1 * bar - 0.3 * max(r_, ox_) + 0.05 * d.height))
