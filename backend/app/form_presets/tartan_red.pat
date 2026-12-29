# Woollen tartan, 50 cm across: red ground with green, navy and thin yellow lines, a 2/2 twill that shows where colours cross
fulled = 0.5       # wool felted over the threads
@pixel(units=256, out="color height")
def sett(x, y):
    bands = [(0, 26, "#8e1f22"), (26, 34, "#1f3d2c"), (34, 36, "#d1a52f"), (36, 50, "#1f3d2c"), (50, 64, "#1b2440"), (64, 78, "#1f3d2c"), (78, 80, "#d1a52f"), (80, 88, "#1f3d2c"), (88, 114, "#8e1f22"), (114, 116, "#e4dccb"), (116, 128, "#8e1f22")]
    i, j = floor(x), floor(y)
    top = (i + j) % 4 < 2
    k = j % 128
    f = y - j
    if top:
        k = i % 128
        f = x - i
    c = (0, 0, 0)
    for a, b, col in bands:
        if k >= a and k < b:
            c = col
    return c, sqrt(max(1 - ((f - 0.5) / 0.56) ** 2, 0))
t    = sett()
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=2)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=3)
hair = scratches(count=1500, length=(0.006, 0.02), width=0.0007, angle_spread=180, curve=0.9, seed=4)
cloth = t.color * (0.62 + 0.3 * t.height + 0.45 * fuzz + 0.15 * soft) + 0.012 * hair
material(relief=0.0035, tile_size=0.5, base=surface(albedo=cloth, roughness=0.92, height=(0.9 - 0.6 * fulled) * t.height + (0.1 + 0.4 * fulled) * fuzz + 0.1 * hair))
