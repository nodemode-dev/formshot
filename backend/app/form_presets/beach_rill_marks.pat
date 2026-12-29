# Rill marks, 1.8 m across: tiny branching gullies like bare trees, cut in the sand by water draining at low tide
@helper
def spot(cx, cy, n, l):
    a, b = cx % (3 * n), cy % (3 * n)
    return (cx + 0.5 + 0.5 * (rnd(a, b, 191 + l) - 0.5)) / n, (cy + 0.5 + 0.5 * (rnd(a, b, 201 + l) - 0.5)) / n
@pixel(units=3, out="d big")
def rill(x, y):
    X = x + 0.1 * fbm(x, y, 0.5, 0.5, 212, 4) + 0.35 * noise(x, y, 1, 1, 214)
    Y = y + 0.1 * fbm(x, y, 0.5, 0.5, 213, 4)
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
                if l < 3 or rnd(cx % (3 * n), cy % (3 * n), 222 + l) < 0.85:
                    d, t = line(X, Y, px, py, qx, qy)
                    wd = 0.05 * 0.62 ** l * (0.4 + 0.6 * t)
                    if d - wd < best:
                        best, big = d - wd, wd
    return best, big
cut  = 0.5         # depth of the gullies
r    = rill()
ch   = r.d.smoothstep(0.012, -0.03)
lip  = (0.05 - abs(r.d - 0.03)).smoothstep(0, 0.05)
soft = fbm(freq=4, octaves=5, gain=0.5, seed=193)
sand = fbm(freq=128, octaves=5, gain=1.0, seed=194)
run  = aniso_noise(scale=(60, 5), octaves=4, gain=0.6, seed=195)
bar  = ch * run.smoothstep(0.5, 0.7)
col  = mix(palette(colors=[(0, "#b49b76"), (0.5, "#c3ab86"), (1, "#a38a66")], size=0.2, seed=196), "#75624a", ch * (1 - bar) * 0.75) * (0.68 + 0.55 * sand)
material(relief=0.022, tile_size=1.8, base=surface(albedo=col, roughness=mix(0.72, 0.16, ch * (1 - bar)), height=0.6 + 0.3 * soft + 0.1 * lip - (0.3 + 0.5 * cut) * ch + 0.12 * bar + 0.04 * sand))
