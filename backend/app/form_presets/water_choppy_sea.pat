# Choppy sea, 12 m across: short steep waves running into each other from all sides, peaked crests, scraps of white caps
@pixel(units=1, out="h cap")
def chop(x, y):
    X = x + 0.03 * noise(x, y, 0.3, 0.3, 21) + 0.012 * noise(x, y, 0.1, 0.1, 22)
    Y = y + 0.03 * noise(x, y, 0.3, 0.3, 23) + 0.012 * noise(x, y, 0.1, 0.1, 24)
    h, s = 0, 0
    for k, (i, j, a) in enumerate(((3, 5, 1.0), (-4, 5, 0.8), (6, 3, 0.6), (-2, 9, 0.55), (9, 7, 0.4), (-11, 6, 0.36), (5, 15, 0.26), (17, 8, 0.2))):
        p = 3.14159 * (i * X + j * Y + rnd(k, 1, 25))
        g = 0.6 + 0.55 * noise(x, y, 0.35, 0.35, 26 + k)
        h += a * g * (1 - abs(sin(p))) ** 1.35
        s += a
    return h / s, 0
wind = 0.5         # white caps
s    = chop()
rip  = warp(fbm(freq=34, octaves=3, gain=0.5, mode="ridged", seed=36), amount=0.02, freq=8, octaves=2, seed=37)
fz   = fbm(freq=50, octaves=6, gain=0.8, seed=38)
h    = s.h * 1.7 + 0.022 * rip
cap  = (s.h * 1.7 - 0.86 + 0.4 * wind + 0.7 * (fz - 0.5)).smoothstep(0, 0.14)
drag = smear(cap, angle=70, length=0.05, mode="average").smoothstep(0.1, 0.8) * fz.smoothstep(0.45, 0.6) * 0.5
fo   = max(cap, drag)
col  = ramp(s.h * 1.5, [(0.12, "#284650"), (0.4, "#3a6870"), (0.65, "#5a908b"), (0.9, "#94bcae")])
material(relief=0.055, tile_size=12, base=surface(albedo=mix(col, "#e6eceb", fo), roughness=0.06 + 0.6 * fo, height=h + 0.03 * fo))
