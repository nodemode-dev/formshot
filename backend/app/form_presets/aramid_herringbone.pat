# Aramid fibre, herringbone, 14 cm across: dry golden tows in broad arrow rows, slightly fuzzy, uncoated armour cloth
coat = 0.1         # gloss of the resin
@pixel(units=32, out="across height id strand along")
def tow(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i, y - j
    n = i % 16
    if n > 7:
        n = 15 - n
    if (n + j) % 4 < 2:
        up = ((n + j) % 4 + b) / 2
        return 0, 0.6 + 0.4 * sin(3.1416 * up) - 0.35 * abs(a - 0.5), 1 + i, a, up
    return 1, 0.75 - 0.35 * abs(b - 0.5), 101 + j, b, a
t    = tow()
r    = tile_random(t.id, seed=59).value
fx   = aniso_noise(scale=(256, 6), octaves=2, gain=0.6, seed=18)
fy   = aniso_noise(scale=(6, 256), octaves=2, gain=0.6, seed=783)
fib  = mix(fx, fy, t.across)
gap  = (0.5 - abs(t.strand - 0.5)).smoothstep(0.06, 0.0)
tone = mix(0.3, 0.62, t.across) * (0.7 + 0.5 * t.height) + 0.35 * (fib - 0.5) + 0.12 * (r - 0.5)
bub  = scatter(count=1, size=0.003, scale=(0.3, 1), softness=1, seed=770)
fine = fbm(freq=128, octaves=3, gain=0.9, seed=329)
body = ramp(tone, [(0, "#96691a"), (0.5, "#cf9f38"), (1, "#edcb73")])

material(relief=0.004, tile_size=0.14, base=surface(albedo=mix(body, "#4d3914", gap * 0.75) * (0.94 + 0.12 * fine), roughness=0.4 - 0.3 * coat + 0.05 * fib + 0.03 * fine, height=0.5 + (1.15 - coat) * 0.4 * t.height + 0.05 * fbm(freq=6, octaves=3, seed=825) - 0.15 * bub))
