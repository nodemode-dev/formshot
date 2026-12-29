# Highland cow hair, 50 cm across: long tousled ginger strands falling over each other in loose waves
wind = 0.5         # how wildly it blows about
@pixel(units=15, out="height id t a")
def strands(x, y):
    best, me, tt, aa = 0, 0, 0, 0
    for p in range(2):
        for g in range(9):
            for f in range(9):
                i, j = floor(x) + g - 4, floor(y) + f - 4
                u, v = i % 15, j % 15
                cx, cy = i + rnd(u, v, p * 31 + 551), j + rnd(u, v, p * 31 + 552)
                th = 1.5708 + (0.5 + 1.6 * wind) * noise(cx, cy, 5, 4, 555) + 0.7 * (rnd(u, v, p * 31 + 556) - 0.5)
                dx, dy = x - cx, y - cy
                t = (dx * cos(th) + dy * sin(th)) / 4.4
                c = dy * cos(th) - dx * sin(th) - 1.1 * (2 * rnd(u, v, p * 31 + 554) - 1) * t * t
                w = 0.3 * (1 - t) ** 0.35
                if t > 0 and t < 1 and abs(c) < w:
                    z = 0.15 + 0.4 * rnd(u, v, p * 31 + 555) + 0.2 * t + 0.25 * sqrt(1 - (c / w) ** 2)
                    if z > best:
                        best, me, tt, aa = z, 1 + u + 15 * v + 225 * p, t, c / w
    return best, me, tt, aa

h1   = strands()
r    = tile_random(h1.id, seed=561).value
fib  = 0.5 + 0.5 * sin(h1.a * 9 + r * 40)
fine = fbm(freq=120, octaves=4, gain=0.9, seed=562)
soft = fbm(freq=3, octaves=5, gain=0.5, seed=563)
col  = ramp(0.45 * r + 0.3 * h1.t + 0.3 * soft, [(0.1, "#7a3a16"), (0.4, "#b4622a"), (0.7, "#d38d4c"), (0.95, "#e9bd84")])
col  = mix("#4a2712", col * (0.6 + 0.35 * fib + 0.15 * fine), h1.height.smoothstep(0.05, 0.3))
material(relief=0.05, tile_size=0.5, base=surface(albedo=col, roughness=0.5 + 0.2 * (1 - fib), height=0.9 * h1.height + 0.05 * fib))
