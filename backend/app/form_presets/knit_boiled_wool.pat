# Boiled wool, 9 cm across: shrunken felted knit, stitches only just show as soft dimples under matted fibres, alpine jacket cloth in loden green
matted = 0.4       # how far the stitches are felted over
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
@pixel(units=14, out="height id ply")
def knit(x, y):
    h, i, j, p = vee(x + 0.25 * noise(x, y, 2.5, 2.5, 35), y * 16 / 14 + 0.3 * noise(x, y, 2.5, 2.5, 36))
    return h, 1 + i % 14 + 14 * (j % 16), p
k    = knit()
soft = k.height.blur(0.006)
mat_ = warp(fbm(freq=22, octaves=6, gain=0.75, seed=137), amount=0.02, freq=20, octaves=4, seed=138)
fuzz = fbm(freq=170, octaves=4, gain=1.0, seed=139)
h1   = scratches(count=3000, length=(0.03, 0.1), width=0.0009, angle_spread=180, curve=1.0, seed=140)
h2   = scratches(count=2600, length=(0.03, 0.12), width=0.0008, angle_spread=180, curve=1.0, seed=141)
form = soft * (1.05 - 0.75 * matted) + 0.45 * mat_
wool = ramp((0.7 * form + 0.28 * fuzz + 0.2 * h1).clamp(), [(0, "#2b3a2c"), (0.45, "#4a6048"), (1, "#879a7c")])
material(relief=0.011, tile_size=0.09, base=surface(albedo=mix(wool, "#26302a", h2 * 0.4), roughness=0.94 + 0.04 * fuzz, height=0.75 * form + 0.1 * fuzz + 0.12 * h1 - 0.08 * h2))
