# Rain on a dark window, 25 cm across: beads of all sizes, a few that ran and left trails of small ones
rain = 0.5         # how much rain
@pixel(units=1, out="bead wide")
def drops(x, y):
    best, wd = 0, 0
    for (n, sz, sd) in ((9, 0.036, 1), (22, 0.017, 4), (54, 0.0075, 7)):
        i0, j0 = floor(x * n), floor(y * n)
        for m in range(3):
            for q in range(3):
                i, j = i0 + m - 1, j0 + q - 1
                u, v = (i + n) % n, (j + n) % n
                if rnd(u, v, sd) < 0.3 + 0.5 * rain:
                    px, py = x - (i + rnd(u, v, sd + 1)) / n, y - (j + rnd(u, v, sd + 2)) / n
                    r = sz * (0.35 + 0.65 * rnd(u, v, sd + 10))
                    e = (px / r) ** 2 + (py / (r * 1.18)) ** 2 + 0.35 * noise(x, y, r * 1.5, r * 1.5, sd + 11)
                    if e < 1:
                        z = sqrt(max(1 - e, 0)) * r / 0.036
                        if z > best:
                            best, wd = z, 1
    return best, wd
b    = drops()
seeds_ = scatter(count=int(6 + 14 * rain), size=0.006, scale=(0.7, 1), seed=2)
run  = trickle(seeds_, length=0.45, spacing=0.02, chance=1, width=0.009, meander=0.01, seed=3)
mist = fbm(freq=5, octaves=6, gain=0.6, seed=4)
h    = max(b.bead, 0.3 * run.out)
on   = h.smoothstep(0.02, 0.06)
col  = mix(mix("#263139", "#3d4b54", mist), mix("#5a6c76", "#a9bcc4", h), on * 0.75)
material(relief=0.018, tile_size=0.25, base=surface(albedo=col, roughness=mix(0.12 + 0.12 * mist, 0.02, on), height=0.05 + 0.9 * h))
