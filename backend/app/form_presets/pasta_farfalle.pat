# Farfalle, tricolour bow tie pasta, 20 cm across: pinched butterflies with zigzag ends heaped every way, plain, spinach green and tomato red, floury
flour = 0.4        # flour left on the pasta
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=6, out="height id a b t")
def ties(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 6, j % 6
            for k in range(1):
                q = 407 + 20 * k
                dx, dy = x - i - 0.5 - 0.75 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.75 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                w = 0.13 + 0.33 * smoothstep(abs(a), 0.02, 0.5)
                zig = abs(b * 9 - floor(b * 9) - 0.5)
                e = min(0.74 + 0.07 * zig - abs(a), w - abs(b))
                if e > 0:
                    pin = smoothstep(abs(a), 0.36, 0.02)
                    t = pin
                    f = 0.5 + 0.5 * cos(b * (9 + 26 * pin))
                    h = 0.12 + 0.5 * z + 0.2 * pin * (0.4 + 0.6 * f) + 0.1 * f * (1 - pin) + 0.18 * (rnd(u, v, q + 6) - 0.5) * a + 0.06 * smoothstep(e, 0, 0.05)
                if h > best:
                    best, me, pa, pb = h, 1 + u + 6 * v + 36 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = ties()
r    = tile_random(p.id, seed=416).value
soft = fbm(freq=6, octaves=6, gain=0.62, seed=424)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=435)
hue  = ramp(tile_random(p.id, seed=442).value, [(0, "#eabf62"), (0.45, "#8f9a4a"), (0.72, "#cf6a3c")], interpolation="constant")
col  = hue * (0.72 + 0.2 * r + 0.25 * soft + 0.2 * fine)
col  = mix(col, "#f0e2b8", (0.5 * soft + 0.5 * fine - 0.62 + 0.3 * flour).smoothstep(0, 0.2) * 0.7)
material(relief=0.06, tile_size=0.2, base=surface(albedo=(mix(col * (0.72 + 0.45 * p.height), "#6d4715", p.height.smoothstep(0.16, 0.02))) * (1 - 0.4 * vary * tile_random(p.id, seed=451).value),
    roughness=0.55 + 0.2 * fine, height=(p.height + 0.008 * fine) * (0.4 + 1.2 * depth)))
