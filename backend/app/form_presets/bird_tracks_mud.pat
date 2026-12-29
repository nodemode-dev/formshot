# Wading bird tracks, 70 cm across: three-toed prints with a short hind toe wandering over soft grey tidal mud
@pixel(units=7, out="press rim")
def step_(x, y):
    press, rim = 0, 0
    for k in range(4):
        X, Y = (y, x) if k % 2 == 1 else (x, y)
        way = 1 if rnd(k, 3, 13) > 0.5 else -1
        for i in range(-1, 2):
            n = floor(Y / 0.7) + i
            m = n % 10
            yy = (n + 0.5) * 0.7
            ph = 6.2832 * (yy / 7 + rnd(k, 1, 13))
            foot = 1 if m % 2 == 0 else -1
            cx = 7 * (k + 0.5 + 0.5 * (rnd(k, 2, 13) - 0.5)) / 4 + 0.8 * sin(ph)
            lean = 0.8 * cos(ph) * 6.2832 / 7
            dx = X - cx
            dx -= 7 * round(dx / 7)
            dy = Y - yy - 0.15 * 0.7 * (rnd(m, k, 14) - 0.5)
            t = lean + 0.35 * (rnd(m, k, 15) - 0.5)
            u, v = (dx - dy * t) * way + 0.17 * foot, (dy + dx * t) * way
            me, q = 1 + m + k * 10, rnd(m, k, 16)
            z = 0
            for ang, L in ((0.0, 0.42), (0.95, 0.34), (-0.95, 0.34), (2.85, 0.13)):
                ex, ey = L * sin(ang), L * cos(ang)
                g, s = line(u + 0.03 * noise(x, y, 0.2, 0.2, 11), v, 0, 0, ex, ey)
                z = max(z, smoothstep(g, 0.05 - 0.028 * s, 0.012) * (0.75 + 0.25 * cos(s * 19)))
                rim = max(rim, smoothstep(g, 0.13, 0.04))
            z = max(z, smoothstep(hypot(u, v), 0.07, 0.03))
            press = max(press, z * (0.6 + 0.4 * q))
    return press, rim
t    = step_()
wet  = 0.5         # film of water left on the mud
soft = fbm(freq=5, octaves=5, gain=0.5, seed=21)
rip  = warp(waves(shape="sine", freq=(2, 13)), amount=0.05, freq=3, octaves=3, seed=22)
hole = scatter(count=90, size=0.004, scale=(0.4, 1), softness=0.3, seed=23)
d    = fine_detail(size=0.02, specks=0.2, pits=0.3, seed=24)
h    = 0.5 + 0.3 * soft + 0.1 * rip + 0.12 * t.rim - 0.55 * t.press - 0.2 * hole.height + 0.03 * d.height
film = (0.5 + 0.22 * wet - h).smoothstep(0, 0.05)
mud  = ramp(soft, [(0.3, "#5d5a54"), (0.5, "#726d65"), (0.7, "#8a8378")]) * (0.7 + 0.6 * d.tone)
material(relief=0.03, tile_size=0.7, base=surface(albedo=mud * (1 - 0.3 * film) * (1 - 0.25 * t.press), roughness=mix(0.42, 0.07, film), height=h))
