# Carbon fibre, satin weave, 10 cm across: long black floats with single short stitches set in slanting rows, smoother than twill
coat = 0.6         # gloss of the resin
@pixel(units=25, out="across height id strand along")
def tow(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i, y - j
    q = (i + 2 * j) % 5
    if q > 0:
        n = 0
        for k in range(1, 5):
            if (i + 2 * (j - k)) % 5 == 0:
                n = k - 1
        l = (n + b) / 4
        return 0, 0.6 + 0.4 * sin(3.1416 * l) - 0.15 * abs(a - 0.5), 1 + i, a, l
    return 1, 0.45 + 0.3 * sin(3.1416 * a) - 0.15 * abs(b - 0.5), 101 + j, b, a
t    = tow()
r    = tile_random(t.id, seed=850).value
fx   = aniso_noise(scale=(256, 6), octaves=2, gain=0.6, seed=116)
fy   = aniso_noise(scale=(6, 256), octaves=2, gain=0.6, seed=246)
fib  = mix(fx, fy, t.across)
gap  = (0.5 - abs(t.strand - 0.5)).smoothstep(0.06, 0.0)
tone = mix(0.2, 0.75, t.across) * (0.7 + 0.5 * t.height) + 0.35 * (fib - 0.5) + 0.12 * (r - 0.5)
bub  = scatter(count=30, size=0.003, scale=(0.3, 1), softness=1, seed=703)
fine = fbm(freq=128, octaves=3, gain=0.9, seed=321)
body = ramp(tone, [(0, "#1c1d1f"), (0.5, "#303235"), (1, "#686c71")])

material(relief=0.0025, tile_size=0.1, base=surface(albedo=mix(body, "#17181a", gap * 0.75) * (0.94 + 0.12 * fine), roughness=0.4 - 0.3 * coat + 0.05 * fib + 0.03 * fine, height=0.5 + (1.15 - coat) * 0.4 * t.height + 0.05 * fbm(freq=6, octaves=3, seed=714) - 0.15 * bub))
