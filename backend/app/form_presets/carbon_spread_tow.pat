# Spread-tow carbon, 24 cm across: very wide paper-thin tapes crossing on the slant in big diamonds, hair-fine gaps and streaky filaments, satin black
coat = 0.45         # gloss of the resin
@pixel(units=8, out="across height id strand along")
def tow(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i, y - j
    p, q = x + y, x - y + 8
    i, j = floor(p), floor(q)
    a, b = p - i, q - j
    i, j = i % 8, j % 8
    up = (i + j) % 2
    if up == 0:
        return 0, 0.7 + 0.3 * sin(3.1416 * b), 1 + i, a, b
    return 1, 0.7 + 0.3 * sin(3.1416 * a), 101 + j, b, a
t    = tow()
r    = tile_random(t.id, seed=710).value
fx   = aniso_noise(scale=(256, 6), octaves=2, gain=0.6, seed=319)
fy   = aniso_noise(scale=(6, 256), octaves=2, gain=0.6, seed=161)
fib  = mix(fx, fy, t.across)
gap  = (0.5 - abs(t.strand - 0.5)).smoothstep(0.018, 0.0)
tone = mix(0.2, 0.75, t.across) * (0.7 + 0.5 * t.height) + 0.35 * (fib - 0.5) + 0.12 * (r - 0.5)
bub  = scatter(count=30, size=0.003, scale=(0.3, 1), softness=1, seed=582)
fine = fbm(freq=128, octaves=3, gain=0.9, seed=416)
@pixel(units=8, out="s")
def streaks(x, y):
    p, q = x + y, x - y
    a, b = noise(p * 4 % 8, 1.5, 0.12, 8, 881) + 0.6 * noise(p * 4 % 8, 4.5, 0.05, 8, 883), noise(q * 4 % 8, 2.5, 0.12, 8, 882) + 0.6 * noise(q * 4 % 8, 5.5, 0.05, 8, 884)
    return 0.5 + 0.5 * mix(a, b, t.across)
streak = streaks()
body = ramp((tone + 0.7 * (streak - 0.5)).clamp(), [(0, "#1c1d1f"), (0.5, "#34363a"), (1, "#7a7e84")])

material(relief=0.0015, tile_size=0.24, base=surface(albedo=mix(body, "#17181a", gap * 0.75) * (0.94 + 0.12 * fine), roughness=0.4 - 0.3 * coat + 0.05 * fib + 0.03 * fine, height=0.5 + (1.15 - coat) * 0.4 * t.height + 0.05 * fbm(freq=6, octaves=3, seed=176) - 0.15 * bub))
