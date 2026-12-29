# Bridal tulle, 6 cm across: two soft layers of six-sided silk net lying askew so that the meshes drift in and out of step, warm white
fluff = 0.3        # soft fibres round the threads
@helper
def cord(d, r):
    return sqrt(max(1 - (d / r) ** 2, 0))
@helper
def hexd(x, y):
    # distance to the wall of a hexagon net, one mesh wide = 1, tall step 0.875
    u, v = x, y / 0.875
    best, two = 9, 9
    for k in range(-1, 2):
        j = floor(v) + k
        off = 0.5 * (j % 2)
        i = floor(x - off)
        for m in range(2):
            d = hypot(x - i - m - off, (v - j) * 0.866)
            if d < best:
                best, two = d, best
            elif d < two:
                two = d
    return (two - best) * 0.5
@pixel(units=21, out="height side id twist")
def lace_(x, y):
    s = 0.35 * sin(6.2832 * x / 21) + 0.35 * sin(6.2832 * y / 21)
    a = cord(hexd(x + 0.8 * s, y * 0.875 / 0.875 + 0.5 * s), 0.09)
    b = cord(hexd(x + 0.45 + 1.1 * sin(6.2832 * y / 21), y + 0.3 - 1.1 * sin(6.2832 * x / 21)), 0.09)
    if a > 0:
        return 0.55 + 0.45 * a, 0, 1, 0.5
    return 0.5 * b, 0, 2, 0.5
w    = lace_()
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=564)
fib  = mix(aniso_noise(scale=(180, 40), octaves=2, gain=0.7, seed=186), aniso_noise(scale=(40, 180), octaves=3, gain=0.8, seed=805), w.side)
r    = tile_random(w.id, seed=773).value
on   = (w.height + 0.05 * fluff * (fuzz - 0.5)).smoothstep(0.03, 0.09)
yarn = mix("#a9a49b", "#efece6", (0.02 + 0.55 * w.height + 0.32 * fib + 0.16 * w.twist + 0.08 * r).clamp()) * (0.9 + 0.2 * fuzz)
under = "#58555c"
body = mix(under, yarn, on)

material(relief=0.004, tile_size=0.06, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.9 * w.height + 0.05 * fib + 0.08 * fluff * fuzz) * on, opacity=on))
