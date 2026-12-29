# Carbon and aramid hybrid, 12 cm across: black tows with a red one in every third place both ways, plain weave, red blocks and dashes under resin, canoes and helmets
coat = 0.8         # gloss of the resin
@pixel(units=18, out="across height id strand along")
def tow(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i, y - j
    up = (i + j) % 2
    if up == 0:
        return 0, 0.6 + 0.4 * sin(3.1416 * b) - 0.15 * abs(a - 0.5), 1 + i + 50 * (i % 3 == 1), a, b
    return 1, 0.6 + 0.4 * sin(3.1416 * a) - 0.15 * abs(b - 0.5), 101 + j + 50 * (j % 3 == 1), b, a
t    = tow()
r    = tile_random(t.id, seed=751).value
fx   = aniso_noise(scale=(256, 6), octaves=2, gain=0.6, seed=764)
fy   = aniso_noise(scale=(6, 256), octaves=2, gain=0.6, seed=107)
fib  = mix(fx, fy, t.across)
gap  = (0.5 - abs(t.strand - 0.5)).smoothstep(0.06, 0.0)
tone = mix(0.3, 0.65, t.across) * (0.7 + 0.5 * t.height) + 0.35 * (fib - 0.5) + 0.12 * (r - 0.5)
bub  = scatter(count=30, size=0.003, scale=(0.3, 1), softness=1, seed=245)
fine = fbm(freq=128, octaves=3, gain=0.9, seed=813)
red  = (t.id > 50) * (t.id < 100) + (t.id > 150)
body = mix(ramp(tone, [(0, "#1c1d1f"), (0.5, "#303235"), (1, "#686c71")]), ramp(tone, [(0, "#7d1a16"), (0.5, "#c0342a"), (1, "#e87a62")]), red)

material(relief=0.0025, tile_size=0.12, base=surface(albedo=mix(body, "#17181a", gap * 0.75) * (0.94 + 0.12 * fine), roughness=0.4 - 0.3 * coat + 0.05 * fib + 0.03 * fine, height=0.5 + (1.15 - coat) * 0.4 * t.height + 0.05 * fbm(freq=6, octaves=3, seed=445) - 0.15 * bub))
