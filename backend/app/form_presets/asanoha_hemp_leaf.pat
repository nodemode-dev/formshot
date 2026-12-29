# Asanoha, hemp leaf, 40 cm across: six-pointed star lattice of thin white lines on crimson silk crepe, woven light between the lines
crinkle = 0.5   # grain of the crepe
sheen = 0.3   # dull shine of the silk
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def hexat(x, y, q):                          # nearest point of a six-sided net, step 1, rows q apart: way to it, its column and row
    px, py, ci, cj = 9, 9, 0, 0
    for J in range(2):
        j = floor(y / q) + J
        i = round(x - 0.5 * (j % 2))
        dx, dy = x - i - 0.5 * (j % 2), y - j * q
        if dx * dx + dy * dy < px * px + py * py:
            px, py, ci, cj = dx, dy, i, j
    return px, py, ci, cj
@pixel(units=7, out="color")
def drawn(x, y):
    x, y = (x + 0.23) % 7, (y + 0.27) % 7
    px, py, i, j = hexat(x, y, 0.875)
    r, a = hypot(px, py), atan2(px, py)
    d = 0.021 - r * abs(sin(near(a, 0.523599)))
    k = floor(a / 1.0472 + 3.0)
    c = mix("#8e2130", "#ad3440", 0.5 * (k % 2) + 0.3 * r)
    c = mix(c, "#efe2d2", ink(d))
    return c
p    = drawn()
peb  = fbm(freq=90, octaves=3, gain=0.7, mode="ridged", seed=386)
yarn = aniso_noise(scale=(200, 60), octaves=3, gain=0.8, seed=387)
hang = fbm(freq=3, octaves=3, gain=0.4, seed=388)
dust = fbm(freq=128, octaves=3, gain=1.0, seed=389)
material(relief=0.0076, tile_size=0.4, base=surface(albedo=p.color.blur(0.0006) * (0.72 + 0.24 * peb + 0.16 * yarn + 0.1 * dust), roughness=(0.78 - 0.35 * sheen - 0.12 * peb + 0.12 * dust).clamp(0.2, 1), height=0.5 * hang + crinkle * 0.14 * peb + 0.03 * yarn))
