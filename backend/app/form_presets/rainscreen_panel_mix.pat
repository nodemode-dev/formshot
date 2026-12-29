# Rainscreen panels, 4.8 m across: through-coloured facade boards of random widths with open shadow joints and small rivets, sand, clay and rust tones
grime = 0.3        # rain marks
shades = 0.6       # how lively the colours are
@pixel(units=12, out="e id dot")
def lay(x, y):
    x, y = (x + 0) % 12, (y + 1.3) % 12
    j = floor(y / 4)
    f = y - 4 * j
    u = x / 12 * 9
    i = floor(u)
    c = [0.0, 0.0]
    lo = i + 0.75 * (rnd(i % 9, j, 1) - 0.5)
    hi = i + 1 + 0.75 * (rnd((i + 1) % 9, j, 1) - 0.5)
    if u < lo:
        i, hi, lo = i - 1, lo, i - 1 + 0.75 * (rnd((i + 8) % 9, j, 1) - 0.5)
    elif u >= hi:
        i, lo, hi = i + 1, hi, i + 2 + 0.75 * (rnd((i + 2) % 9, j, 1) - 0.5)
    a, b = (u - lo) * 1.3333333, (hi - u) * 1.3333333
    m = min(a, b)
    q = min(abs(f - 0.22), min(abs(f - 2), abs(f - 3.78)))
    return min(m, min(f, 4 - f)), 1 + (i + 9) % 9 + 9 * j, smoothstep(hypot(m - 0.13, q), 0.045, 0.032)
w    = lay()
own  = tile_random(w.id, seed=1681).value
fib  = aniso_noise(scale=(90, 260), octaves=4, gain=0.75, seed=1682)
d    = fine_detail(id=w.id, size=0.03, specks=0.35, pits=0.1, seed=1684)
on   = w.e.smoothstep(0.025, 0.04)
wall = mix("#bda789", ramp(own, ["#c9b796", "#a8654a", "#d8ccb4", "#8a5a48", "#b98f63", "#9d9484"]), 0.25 + 0.75 * shades) * (0.7 + 0.25 * fib + 0.35 * d.tone)
run  = water_stains(source=1 - on, length=0.09, width=0.012, strength=0.8, seed=1685).out
wall = mix(wall, "#6b6152", grime * run)
wall = mix("#272422", mix(wall, "#c9c6bf", 0.8 * w.dot), on)
material(relief=0.008, tile_size=4.8, base=surface(albedo=wall, roughness=0.8, height=on * (0.85 + 0.1 * own) + 0.12 * w.dot + 0.02 * fib))
