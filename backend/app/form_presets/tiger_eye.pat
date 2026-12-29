# Tiger eye, 10 cm across: silky gold and brown ribbons of fibre whose shine moves from band to band as in a cat eye

wave = 0.5         # how wavy the ribbons are
@pixel(units=6, out="t sway")
def silk(x, y, k):
    a = 6.2832 / 6
    w = k * (0.55 * sin(a * x + 0.6 * sin(a * y)) + 0.22 * sin(a * 3 * x + 2 * sin(a * y + 1)) + 0.1 * noise(x, y, 0.8, 1.6, 2361))
    kink = k * 0.25 * abs(sin(a * 1.5 * x * 2 + noise(x, y, 3, 3, 2362)))
    return y + w + kink, w + kink
s = silk(k=wave)
@pixel(units=6, out="band thin fibre")
def ribbons_(x, y, t, w):
    return noise(x, t, 6, 0.42, 2363), noise(x, t, 3, 0.09, 2364), noise(x + 0.35 * sin(t * 9.42478), y, 0.028, 0.75, 2365)
r = ribbons_(s.t, s.sway)
d = fine_detail(size=0.012, specks=0.15, pits=0.02, seed=2366)
v = 0.5 + 0.5 * r.band + 0.17 * r.thin + 0.1 * r.fibre
stone = ramp(v, [(0.05, "#2c1a12"), (0.25, "#5f3517"), (0.42, "#9c5f1f"), (0.58, "#d3942f"), (0.74, "#f0cf72"), (0.88, "#b97722"), (1, "#5a3216")]) * (0.88 + 0.16 * r.fibre) * (0.84 + 0.32 * d.tone)
material(relief=0.0004, tile_size=0.1, base=surface(albedo=stone, roughness=0.12 + 0.1 * (0.5 + 0.5 * r.fibre), height=0.5 + 0.04 * r.fibre + 0.04 * d.height))
