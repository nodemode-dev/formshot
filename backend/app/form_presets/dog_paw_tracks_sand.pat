# Dog paw prints, 1.2 m across: pads, four toes and claw nicks trotting across firm yellow sand
@pixel(units=7, out="press rim")
def paw(x, y):
    press, rim = 0, 0
    for k in range(3):
        X, Y = (y, x) if k % 2 == 1 else (x, y)
        way = 1 if rnd(k, 3, 53) > 0.5 else -1
        for i in range(-1, 2):
            n = floor(Y / 0.7) + i
            m = n % 10
            yy = (n + 0.5) * 0.7
            ph = 6.2832 * (yy / 7 + rnd(k, 1, 53))
            foot = 1 if m % 2 == 0 else -1
            cx = 7 * (k + 0.5 + 0.5 * (rnd(k, 2, 53) - 0.5)) / 3 + 0.7 * sin(ph)
            lean = 0.7 * cos(ph) * 6.2832 / 7
            dx = X - cx
            dx -= 7 * round(dx / 7)
            dy = Y - yy - 0.15 * 0.7 * (rnd(m, k, 54) - 0.5)
            t = lean + 0.35 * (rnd(m, k, 55) - 0.5)
            u, v = (dx - dy * t) * way + 0.2 * foot, (dy + dx * t) * way
            me, q = 1 + m + k * 10, rnd(m, k, 56)
            z = smoothstep(hypot(u * 0.92, (v + 0.12 + 0.5 * u * u) * 1.25), 0.17, 0.1)
            for tx, ty, tr in ((-0.18, 0.1, 0.075), (-0.075, 0.24, 0.08), (0.075, 0.24, 0.08), (0.18, 0.1, 0.075)):
                e = hypot((u - tx) * 1.15 + 0.1 * (v - ty) * tx * 6, (v - ty) * 0.85)
                z = max(z, 0.9 * smoothstep(e, tr, tr * 0.45))
                z = max(z, 0.8 * smoothstep(hypot(u - tx * 1.15, v - ty - 0.125), 0.024, 0.008))
            press = max(press, z * (0.7 + 0.3 * q))
            rim = max(rim, smoothstep(hypot(u, v - 0.03), 0.46, 0.27))
    return press, rim
t    = paw()
wind = 0.4         # ripples blown over the sand
sand = fbm(freq=128, octaves=5, gain=1.0, seed=61)
soft = fbm(freq=4, octaves=5, gain=0.5, seed=62)
rip  = warp(waves(shape="sine", freq=(17, 5)), amount=0.05, freq=3, octaves=3, seed=63)
sh   = scatter(count=50, shape="chip", size=0.008, scale=(0.3, 1), seed=64).height
throw_ = (t.rim * fbm(freq=40, octaves=5, gain=0.8, seed=65)).smoothstep(0.35, 0.7) * (1 - t.press)
h    = 0.5 + 0.25 * soft + 0.2 * wind * rip * (1 - t.rim) + 0.14 * t.rim + 0.1 * throw_ - 0.6 * t.press + 0.03 * sand
col  = palette(colors=[(0, "#c2a06a"), (0.5, "#cfb07c"), (1, "#b38f5a")], size=0.18, speckle=0.35, seed=66) * (0.62 + 0.6 * sand)
material(relief=0.035, tile_size=1.2, base=surface(albedo=mix(col * (1 - 0.28 * t.press), "#ece4d6", sh.smoothstep(0.2, 0.5) * 0.8), roughness=0.92, height=h + 0.05 * sh))
