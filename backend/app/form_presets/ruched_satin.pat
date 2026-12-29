# Ruched satin, 40 cm across: satin gathered on hidden rows of stitching, short soft folds run from seam to seam like waves in sand, dark cherry
gather = 0.6       # tightness of the gathers
@pixel(units=4, out="env row")
def rows_(x, y):
    x = (x + 0.5) % 4
    f = x - floor(x)
    return sin(3.1416 * f), floor(x)
p    = rows_()
@pixel(units=4, out="g")
def folds_(x, y):
    x = (x + 0.5) % 4
    n = floor(x)
    f = x - n
    s = 0
    for k in range(3):
        q = 7 * (k + 1) + 2 * (n % 2)
        ph = 6.2832 * rnd(n, k, 931)
        s = s + (0.55 / (k + 1)) * sin(6.2832 * (y * q / 4 + 0.22 * sin(3.1416 * f + n) + 0.12 * noise(x, y, 0.5, 0.5, 932 + k)) + ph)
    return 0.5 + 0.5 * s
g    = folds_()
thr  = aniso_noise(scale=(480, 30), octaves=3, gain=0.8, seed=304)
nap  = fbm(freq=128, octaves=3, gain=0.9, seed=818)
puff_ = p.env.pow(0.5)
hh   = puff_ * (0.55 + gather * 0.75 * (g.g - 0.5)) + 0.25 * (1 - puff_) * g.g
body = ramp((0.75 * g.g + 0.2 * thr + 0.1 * puff_).clamp(), [(0, "#3f0a18"), (0.4, "#8a1c34"), (0.8, "#c84a62"), (1, "#eaa0ac")])
body = mix(body * 0.55, body, p.env.smoothstep(0, 0.3))
material(relief=0.034, tile_size=0.4, base=surface(albedo=body, roughness=0.26 + 0.14 * thr + 0.06 * nap, height=hh))
