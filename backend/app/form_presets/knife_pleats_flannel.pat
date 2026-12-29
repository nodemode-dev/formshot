# Knife pleats, 50 cm across: groups of sharp folds laid to one side with a flat panel between, each edge pressed to a line, pewter grey flannel skirt
press = 0.7        # sharpness of the edges
cuts = [0.8, 1.6, 2.4, 3.2, 6, 6.8, 7.6, 8.4, 9.2, 11.6]
@pixel(units=12, out="h_ id e f")
def pleat(x, y):
    s = x + 0.035 * sin(6.2832 * y / 12) + 0.03 * noise(x, y, 1.2, 5, 911)
    lo, hi, me = -0.4, 0.8, 0
    for k, c in enumerate(cuts):
        if s >= c:
            lo, me = c, k + 1
    hi = 12.8
    if me < 10:
        hi = cuts[me]
    if me == 0:
        lo = -0.4
    f = clamp(1 - (hi - s) / 0.8, 0, 1)
    g = min((s - lo) / 0.8, 1)
    return 0.12 + 0.88 * f ** 0.8 * smoothstep(hi - s, 0, 0.03), 1 + me % 10, smoothstep(hi - s, 0.09, 0.02), g
p    = pleat()
gx, gy = aniso_noise(scale=(420, 50), octaves=3, gain=0.8, seed=754), aniso_noise(scale=(50, 420), octaves=3, gain=0.8, seed=214)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=808)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=333)
yarn = 0.45 * gx + 0.45 * gy + 0.1 * fine
r    = tile_random(p.id, seed=714).value
body = mix("#6c6e73", "#a6a8ab", (0.7 * yarn + 0.3 * fine).clamp()) * (0.42 + 0.58 * p.f.smoothstep(0, 0.22)) * (0.95 + 0.08 * r)
body = mix(body, "#c5c6c8", p.e * press * 0.45)
material(relief=0.022, tile_size=0.5, base=surface(albedo=body, roughness=0.88 - 0.25 * p.e * press, height=p.h_ + 0.03 * yarn + 0.05 * soft))
