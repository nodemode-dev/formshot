# Bare footprints, 1.5 m across: heel, arch and five toes pressed crisp in smooth wet sand at the edge of the sea
@pixel(units=5, out="press rim")
def foot_(x, y):
    press, rim = 0, 0
    for k in range(3):
        X, Y = (y, x) if k % 2 == 1 else (x, y)
        way = 1 if rnd(k, 3, 113) > 0.5 else -1
        for i in range(-1, 2):
            n = floor(Y / 0.625) + i
            m = n % 8
            yy = (n + 0.5) * 0.625
            ph = 6.2832 * (yy / 5 + rnd(k, 1, 113))
            foot = 1 if m % 2 == 0 else -1
            cx = 5 * (k + 0.5 + 0.5 * (rnd(k, 2, 113) - 0.5)) / 3 + 0.45 * sin(ph)
            lean = 0.45 * cos(ph) * 6.2832 / 5
            dx = X - cx
            dx -= 5 * round(dx / 5)
            dy = Y - yy - 0.15 * 0.625 * (rnd(m, k, 114) - 0.5)
            t = lean + 0.35 * (rnd(m, k, 115) - 0.5)
            u, v = (dx - dy * t) * way + 0.24 * foot, (dy + dx * t) * way
            me, q = 1 + m + k * 8, rnd(m, k, 116)
            s = u * foot * way
            heel = hypot(s * 1.05, (v + 0.27) * 0.85) - 0.105
            ball = hypot((s + 0.01) * 0.86, (v - 0.13) * 0.95) - 0.135
            g, p = line(s, v, 0.045, -0.25, 0.06, 0.1)
            e = min(min(heel, ball), g - 0.062)
            z = smoothstep(e, 0.012, -0.045) * (0.65 + 0.35 * smoothstep(abs(v + 0.05), 0.05, 0.2))
            for i2, (tx, ty, tr) in enumerate(((-0.1, 0.33, 0.052), (-0.025, 0.36, 0.036), (0.038, 0.335, 0.033), (0.09, 0.295, 0.03), (0.132, 0.245, 0.028))):
                z = max(z, 0.9 * smoothstep(hypot(s - tx, (v - ty) * 0.85), tr, tr * 0.4))
            press = max(press, z)
            rim = max(rim, smoothstep(e, 0.12, 0.01))
    return press, rim
t    = foot_()
tide = 0.5         # water left in the prints
soft = fbm(freq=4, octaves=5, gain=0.5, seed=121)
sand = fbm(freq=128, octaves=5, gain=0.95, seed=122)
sw   = warp(fbm(freq=2, octaves=3, gain=0.4, mode="ridged", seed=123), amount=0.05, freq=5, octaves=3, seed=124).smoothstep(0.93, 0.98)
h    = 0.5 + 0.2 * soft + 0.13 * t.rim - 0.6 * t.press + 0.02 * sand + 0.03 * sw
lev  = 0.05 + 0.32 * tide
wat  = (lev - h).smoothstep(-0.01, 0.02)
halo = (t.rim - t.press).clamp()
col  = mix("#9a8462", "#b49d78", soft.smoothstep(0.35, 0.65)) * (0.7 + 0.55 * sand)
col  = mix(mix(col, "#cbb692", halo * 0.55), "#e5dccb", sw * 0.6)
material(relief=0.035, tile_size=1.5, base=surface(albedo=col * (1 - 0.3 * t.press), roughness=mix(0.4 + 0.3 * halo + 0.1 * sand, 0.04, wat), height=max(h, lev)))
