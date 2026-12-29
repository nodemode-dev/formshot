# Theatre curtain, 2 m across: deep heavy upright folds with bright ridges and black valleys, plum-red stage velvet
deep = 0.6         # depth of the folds
@pixel(units=1, out="h_")
def cur(x, y):
    s = 0
    u = x + 0.012 * sin(6.2832 * y + 9 * x) + 0.02 * noise(x, y, 0.2, 0.9, 961)
    for k in range(3):
        s = s + (0.62 / (k + 1)) * abs(sin(3.1416 * ((3 + 3 * k) * u * 2 + 0.37 * k + 0.1 * sin(6.2832 * u))))
    return s / 1.1
c    = cur()
nap  = fbm(freq=128, octaves=4, gain=1.0, seed=392)
lie  = aniso_noise(scale=(60, 5), octaves=4, gain=0.6, seed=390)
lit  = c.h_.smoothstep(0.25, 0.95)
body = ramp((0.72 * lit + 0.28 * lie).clamp(), [(0, "#250a14"), (0.4, "#5a1029"), (0.75, "#96284a"), (1, "#cf6a84")]) * (0.8 + 0.4 * nap)
material(relief=0.16, tile_size=2, base=surface(albedo=body, roughness=0.82 - 0.14 * lit, height=(0.4 + deep) * c.h_ + 0.015 * lie + 0.004 * nap))
