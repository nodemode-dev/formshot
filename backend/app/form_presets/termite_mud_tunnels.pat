# Termite sheeting, 50 cm across: branching covered runways of chewed mud pellets glued over hard baked soil
@helper
def spot(cx, cy, n, l):
    a, b = cx % (3 * n), cy % (3 * n)
    return (cx + 0.5 + 0.5 * (rnd(a, b, 291 + l) - 0.5)) / n, (cy + 0.5 + 0.5 * (rnd(a, b, 301 + l) - 0.5)) / n
@pixel(units=3, out="d big")
def run(x, y):
    X = x + 0.16 * fbm(x, y, 0.5, 0.5, 312, 4) + 0.55 * noise(x, y, 1, 1, 314)
    Y = y + 0.16 * fbm(x, y, 0.5, 0.5, 313, 4)
    best, big = 9, 0
    for l, n in enumerate((1, 2, 4)):
        for j in range(-1, 2):
            for i in range(-1, 2):
                cx, cy = floor(X * n) + i, floor(Y * n) + j
                px, py = spot(cx, cy, n, l)
                if l == 0:
                    qx, qy = spot(cx, cy + 1, 1, 0)
                else:
                    qx, qy = spot(floor(cx / 2), floor(cy / 2), n / 2, l - 1)
                if l < 2 or rnd(cx % (3 * n), cy % (3 * n), 322 + l) < 0.5:
                    d, t = line(X, Y, px, py, qx, qy)
                    wd = 0.075 * 0.75 ** l * (0.7 + 0.3 * t)
                    if d - wd < best:
                        best, big = d - wd, wd
    return best, big
t    = run()
built = 0.6        # thickness of the tunnels
bead = worley(scale=130, bend=0.2, seed=294)
q    = tile_random(bead.id, seed=295).value
tube = (0 - t.d / 0.06).clamp().pow(0.55)
br   = (fbm(freq=7, octaves=5, gain=0.6, seed=296) - 0.6).smoothstep(0, 0.03)
on   = tube.smoothstep(0.1, 0.35) * (1 - br)
crk  = fractures(mode="network", scale=9, width=0.004, wiggle=0.5, branches=0.5, seed=297).depth
d    = fine_detail(size=0.03, specks=0.4, pits=0.4, seed=298)
hard = palette(colors=[(0, "#a87950"), (0.5, "#ba8b60"), (1, "#96663f")], size=0.15, seed=299) * (0.52 + 0.95 * d.tone)
hard = mix(mix(hard, "#6b4527", crk * 0.7), "#8d6a4a", (tube * br).smoothstep(0, 0.4) * 0.6)
mud  = mix("#6b4a34", "#8a6246", q) * (0.7 + 0.5 * bead.border.smoothstep(0, 0.3))
h    = 0.25 - 0.15 * crk + 0.05 * d.height + on * (0.15 + 0.6 * built * tube + 0.06 * (1 - bead.f1))
material(relief=0.055, tile_size=0.5, base=surface(albedo=mix(hard, mud, on), roughness=0.95, height=h - 0.06 * tube * br))
