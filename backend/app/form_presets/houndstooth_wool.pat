# Houndstooth, 24 cm across: broken checks of black and cream wool, fulled soft so the threads just show
fulled = 0.5       # how far the weave has felted together
@pixel(units=96, out="dark height")
def tooth(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i, y - j
    top = (i + j) % 4 < 2
    dark = 0
    if top:
        if i % 8 < 4:
            dark = 1
        return dark, sqrt(max(1 - ((a - 0.5) / 0.56) ** 2, 0))
    if j % 8 < 4:
        dark = 1
    return dark, sqrt(max(1 - ((b - 0.5) / 0.56) ** 2, 0)) * 0.9
t    = tooth()
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=2)
hair = scratches(count=1800, length=(0.01, 0.03), width=0.0009, angle_spread=180, curve=0.9, seed=3)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=4)
black = mix("#1c1a1a", "#3e3a39", fuzz)
cream = mix("#b9ad97", "#ece3d0", 0.7 * fuzz + 0.3 * soft)
cloth = mix(cream, black, t.dark) * (0.72 + 0.3 * t.height)
material(relief=0.007, tile_size=0.24, base=surface(albedo=mix(cloth, "#8d857a", hair * 0.3), roughness=0.93, height=(0.75 - 0.35 * fulled) * t.height + 0.25 * fuzz + 0.12 * hair))
