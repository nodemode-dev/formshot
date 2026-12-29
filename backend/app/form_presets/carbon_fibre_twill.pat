# Carbon fibre, 10 cm across: flat black tows in a 2/2 twill that flash by turns, sealed under clear resin
coat = 0.8         # gloss of the resin
@pixel(units=24, out="across height id strand")
def tow(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i, y - j
    if (i + j) % 4 < 2:
        up = ((i + j) % 4 + b) / 2
        return 0, 0.6 + 0.4 * sin(3.1416 * up) - 0.15 * abs(a - 0.5), 1 + i, a
    ur = ((i + j) % 4 - 2 + a) / 2
    return 1, 0.6 + 0.4 * sin(3.1416 * ur) - 0.15 * abs(b - 0.5), 101 + j, b
t    = tow()
r    = tile_random(t.id, seed=2).value
fx   = aniso_noise(scale=(256, 6), octaves=2, gain=0.6, seed=3)
fy   = aniso_noise(scale=(6, 256), octaves=2, gain=0.6, seed=4)
fib  = mix(fx, fy, t.across)
gap  = (0.5 - abs(t.strand - 0.5)).smoothstep(0.06, 0.0)
tone = mix(0.2, 0.75, t.across) * (0.7 + 0.5 * t.height) + 0.35 * (fib - 0.5) + 0.12 * (r - 0.5)
bub  = scatter(count=30, size=0.003, scale=(0.3, 1), softness=1, seed=5)
material(relief=0.0025, tile_size=0.1, base=surface(albedo=mix(ramp(tone, [(0, "#18191b"), (0.5, "#2f3134"), (1, "#5d6165")]), "#0e0e0f", gap * 0.8), roughness=0.34 - 0.27 * coat + 0.04 * fib, height=0.6 + (1 - coat) * 0.4 * t.height + 0.05 * fbm(freq=6, octaves=3, seed=6) - 0.15 * bub))
