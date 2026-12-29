# Deer tracks, 90 cm across: cloven hoof prints, two pointed halves each, crossing damp brown forest earth
@pixel(units=6, out="press rim")
def slot(x, y):
    press, rim = 0, 0
    for k in range(3):
        X, Y = (y, x) if k % 2 == 1 else (x, y)
        way = 1 if rnd(k, 3, 33) > 0.5 else -1
        for i in range(-1, 2):
            n = floor(Y / 0.6) + i
            m = n % 10
            yy = (n + 0.5) * 0.6
            ph = 6.2832 * (yy / 6 + rnd(k, 1, 33))
            foot = 1 if m % 2 == 0 else -1
            cx = 6 * (k + 0.5 + 0.5 * (rnd(k, 2, 33) - 0.5)) / 3 + 0.6 * sin(ph)
            lean = 0.6 * cos(ph) * 6.2832 / 6
            dx = X - cx
            dx -= 6 * round(dx / 6)
            dy = Y - yy - 0.15 * 0.6 * (rnd(m, k, 34) - 0.5)
            t = lean + 0.35 * (rnd(m, k, 35) - 0.5)
            u, v = (dx - dy * t) * way + 0.16 * foot, (dy + dx * t) * way
            me, q = 1 + m + k * 10, rnd(m, k, 36)
            uu = abs(u) - 0.085 - 0.03 * smoothstep(v, 0.1, 0.3)
            wd = 0.085 * smoothstep(v, 0.3, 0.0) + 0.01
            e = max(abs(uu) - wd * smoothstep(v, -0.26, -0.1), abs(v) - 0.3)
            z = smoothstep(e, 0.012, -0.03) * (0.72 + 0.6 * v)
            dew = hypot(abs(u) - 0.14, v + 0.4) - 0.03
            z = max(z, 0.55 * smoothstep(dew, 0.01, -0.02) * smoothstep(q, 0.45, 0.55))
            press = max(press, z)
            rim = max(rim, smoothstep(e, 0.12, 0.02))
    return press, rim
t    = slot()
crumb = 0.5        # crumbs and litter on the ground
soft = fbm(freq=6, octaves=7, gain=0.62, seed=41)
g    = rocks(density=0.3 + 0.7 * crumb * (1 - t.rim), size=0.028, smallest=0.004, large=0.1, amount=0.8, chunky=0.6, rough=0.8, rounding=0.5, seed=42)
nd   = scratches(density=1 - t.press, count=int(40 + 320 * crumb), length=(0.02, 0.07), width=0.0024, angle_spread=180, curve=0.25, profile="round", seed=43).smoothstep(0.3, 0.6)
d    = fine_detail(size=0.02, specks=0.35, pits=0.4, seed=44)
soil = palette(colors=[(0, "#4c3b2b"), (0.5, "#614c38"), (0.8, "#755e47"), (1, "#3c2e22")], size=0.1, seed=45) * (0.55 + 0.9 * d.tone)
soil = mix(soil * (1 - 0.25 * t.press), "#a07a4c", nd * 0.8)
h    = 0.5 + 0.22 * soft + 0.14 * g.height * (1 - t.press) + 0.16 * t.rim - 0.75 * t.press + 0.04 * d.height + 0.03 * nd
material(relief=0.045, tile_size=0.9, base=surface(albedo=soil, roughness=0.92 - 0.45 * t.press, height=h))
