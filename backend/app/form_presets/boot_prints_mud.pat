# Boot prints in mud, 1.3 m across: work boot soles with deep lugs and heel blocks sunk in sticky brown mud, squeezed edges
@pixel(units=5, out="press rim")
def boot(x, y):
    press, rim = 0, 0
    for k in range(3):
        X, Y = (y, x) if k % 2 == 1 else (x, y)
        way = 1 if rnd(k, 3, 93) > 0.5 else -1
        for i in range(-1, 2):
            n = floor(Y / 0.625) + i
            m = n % 8
            yy = (n + 0.5) * 0.625
            ph = 6.2832 * (yy / 5 + rnd(k, 1, 93))
            foot = 1 if m % 2 == 0 else -1
            cx = 5 * (k + 0.5 + 0.5 * (rnd(k, 2, 93) - 0.5)) / 3 + 0.35 * sin(ph)
            lean = 0.35 * cos(ph) * 6.2832 / 5
            dx = X - cx
            dx -= 5 * round(dx / 5)
            dy = Y - yy - 0.15 * 0.625 * (rnd(m, k, 94) - 0.5)
            t = lean + 0.35 * (rnd(m, k, 95) - 0.5)
            u, v = (dx - dy * t) * way + 0.3 * foot, (dy + dx * t) * way
            me, q = 1 + m + k * 8, rnd(m, k, 96)
            wd = 0.155 - 0.05 * smoothstep(v, 0.0, -0.14) + 0.045 * smoothstep(v, -0.18, -0.3) - 0.3 * max(0, v - 0.26) - 0.3 * max(0, -0.38 - v)
            e = max(abs(u + 0.02 * foot * way) - wd, abs(v) - 0.47)
            gap_ = smoothstep(abs(v + 0.17), 0.05, 0.03)
            s = v * 9 + 2.2 * abs(u)
            lug = smoothstep(abs(s - floor(s) - 0.5), 0.16, 0.24) if v > -0.15 else smoothstep(abs((v + 0.3) * 11 - floor((v + 0.3) * 11) - 0.5), 0.16, 0.24)
            mid = smoothstep(abs(u), 0.012, 0.03)
            inn = smoothstep(e, 0.0, -0.022)
            edge = smoothstep(e, -0.045, -0.03)
            z = inn * (0.42 + 0.58 * max(lug * mid, edge)) * (1 - 0.7 * gap_)
            press = max(press, z)
            rim = max(rim, smoothstep(e, 0.16, 0.02) * (1 - inn))
    return press, rim
t    = boot()
wet  = 0.5         # wet shine
lump = fbm(freq=9, octaves=7, gain=0.62, seed=101)
d    = fine_detail(size=0.02, specks=0.35, pits=0.45, seed=102)
st   = scratches(density=1 - t.press, count=90, length=(0.02, 0.08), width=0.003, angle_spread=180, curve=0.4, profile="round", seed=103).smoothstep(0.3, 0.6)
h    = 0.6 + 0.2 * lump - 0.55 * t.press + 0.25 * t.rim * (0.3 + lump) + 0.05 * d.height
mud  = palette(colors=[(0, "#5c4833"), (0.5, "#725a42"), (0.8, "#87705a"), (1, "#4a3827")], size=0.14, seed=104) * (0.55 + 0.9 * d.tone)
gl   = wet * (t.press * 0.8 + 0.5 * (lump - 0.45).smoothstep(0, 0.2))
material(relief=0.045, tile_size=1.3, base=surface(albedo=mix(mud * (1 - 0.22 * t.press), "#ab946c", st * 0.7), roughness=0.85 - 0.6 * gl, height=h + 0.03 * st))
