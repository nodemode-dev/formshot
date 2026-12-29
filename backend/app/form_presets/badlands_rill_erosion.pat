# Badlands rills, 120 m across: bare clay slopes cut by branching gullies with knife-edged ridges between them, seen from above
@helper
def spot(cx, cy, n, l):
    a, b = cx % (3 * n), cy % (3 * n)
    return (cx + 0.5 + 0.5 * (rnd(a, b, 81 + l) - 0.5)) / n, (cy + 0.5 + 0.5 * (rnd(a, b, 91 + l) - 0.5)) / n
@pixel(units=3, out="d big")
def rills(x, y):
    X = x + 0.12 * fbm(x, y, 0.6, 0.6, 102, 4) + 0.55 * noise(x, y, 1, 1, 104)
    Y = y + 0.12 * fbm(x, y, 0.6, 0.6, 103, 4)
    best, big = 9, 0
    for l, n in enumerate((1, 2, 4, 8)):
        for j in range(-1, 2):
            for i in range(-1, 2):
                cx, cy = floor(X * n) + i, floor(Y * n) + j
                px, py = spot(cx, cy, n, l)
                if l == 0:
                    qx, qy = spot(cx, cy + 1, 1, 0)
                else:
                    qx, qy = spot(floor(cx / 2), floor(cy / 2), n / 2, l - 1)
                if l < 3 or rnd(cx % (3 * n), cy % (3 * n), 112 + l) < 1.0:
                    d, t = line(X, Y, px, py, qx, qy)
                    wd = 0.05 * 0.6 ** l * (0.4 + 0.6 * t)
                    if d - wd < best:
                        best, big = d - wd, wd
    return best, big
sharp = 0.5        # how sharp the ridges stand
r    = rills()
slope = r.d.smoothstep(0, 0.42).pow(0.62)
rib  = aniso_noise(scale=(70, 60), octaves=4, gain=0.6, seed=83)
d    = fine_detail(size=0.02, specks=0.35, pits=0.3, seed=84)
bed  = (r.d.smoothstep(0.012, -0.006))
soft = fbm(freq=3, octaves=6, gain=0.6, seed=85)
h    = mix(slope, slope.pow(1.7), sharp) + 0.1 * (rib - 0.5) * slope + 0.1 * soft
clay = palette(colors=[(0, "#b7a78c"), (0.45, "#c9bca0"), (0.75, "#a3917a"), (1, "#d8cdb4")], size=0.16, seed=86) * (0.55 + 0.5 * d.tone + 0.35 * slope)
clay = mix(clay, "#9a7462", (0.06 - abs(slope + 0.2 * soft - 0.62)).smoothstep(0, 0.05) * 0.6)
material(relief=0.075, tile_size=120, base=surface(albedo=mix(clay, "#e0d8c4", bed * 0.85), roughness=0.95, height=h + 0.03 * d.height))
