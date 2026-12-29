# Hare tracks in snow, 2 m across: groups of four, two long hind feet ahead of two small round ones, bounding over soft fresh snow
@pixel(units=6, out="press rim drag")
def hop(x, y):
    press, rim, drag = 0, 0, 0
    for k in range(3):
        X, Y = (y, x) if k % 2 == 1 else (x, y)
        way = 1 if rnd(k, 3, 193) > 0.5 else -1
        for i in range(-1, 2):
            n = floor(Y / 1) + i
            m = n % 6
            yy = (n + 0.5) * 1
            ph = 6.2832 * (yy / 6 + rnd(k, 1, 193))
            foot = 1 if m % 2 == 0 else -1
            cx = 6 * (k + 0.5 + 0.5 * (rnd(k, 2, 193) - 0.5)) / 3 + 0.6 * sin(ph)
            lean = 0.6 * cos(ph) * 6.2832 / 6
            dx = X - cx
            dx -= 6 * round(dx / 6)
            dy = Y - yy - 0.15 * 1 * (rnd(m, k, 194) - 0.5)
            t = lean + 0.35 * (rnd(m, k, 195) - 0.5)
            u, v = (dx - dy * t) * way + 0 * foot, (dy + dx * t) * way
            me, q = 1 + m + k * 6, rnd(m, k, 196)
            u = (dx - dy * t) * way + 0.03 * foot
            z = 0
            for i2, (px, py, sx, sy) in enumerate(((-0.13, 0.22, 0.062, 0.14), (0.13, 0.17, 0.062, 0.14), (0.02, -0.12, 0.05, 0.062), (-0.03, -0.34, 0.05, 0.062))):
                e = hypot((u - px - 0.1 * (py - v) * px) / sx, (v - py - 0.05 * (rnd(m, k + 5 * i2, 191) - 0.5)) / sy) + 0.14 * noise(x, y, 0.12, 0.12, 192)
                z = max(z, smoothstep(e, 1.15, 0.6))
                rim = max(rim, smoothstep(e, 2.0, 1.2))
            drag = max(drag, 0.35 * smoothstep(abs(u), 0.06, 0.01) * smoothstep(abs(v + 0.62), 0.16, 0.05))
            press = max(press, z)
    return press, rim, drag
powder = 0.5       # sparkle of the fresh snow
t    = hop()
soft = fbm(freq=3, octaves=5, gain=0.5, seed=201)
fine = fbm(freq=128, octaves=5, gain=1.0, seed=202)
clod = rocks(density=t.rim * (1 - t.press) * 0.5, size=0.012, smallest=0.003, large=0.3, amount=0.6, chunky=0.8, rounding=0.7, seed=203)
spk  = (white_noise(cells=512, seed=204) - 0.985).smoothstep(0, 0.01)
low  = max(t.press, t.drag)
on   = 1 - clod.ground
h    = 0.55 + 0.35 * soft + 0.09 * t.rim - 0.62 * low + 0.12 * clod.height * on + 0.03 * fine
col  = mix(mix("#dde5ea", "#f0f0ee", 0.6 * fine + 0.4 * soft), "#a9bfd2", low * 0.65)
material(relief=0.045, tile_size=2, base=surface(albedo=col, roughness=0.72 - 0.5 * spk * powder, height=h))
