# Komon, sharkskin dots, 6 cm across: thousands of tiny white dots in overlapping arcs on slate violet silk crepe, seen close
crinkle = 0.5   # grain of the crepe
sheen = 0.4   # dull shine of the silk
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=3, out="color")
def drawn(x, y):
    b, qx, qy, jj = 9, 0, 1, 0
    for K in range(4):
        j = floor(y * 4) + K
        i = round(x - 0.5 * (j % 2))
        dx, dy = x - i - 0.5 * (j % 2), y - j / 4 - 0.0
        if hypot(dx, dy) < 0.5:
            b, qx, qy, jj = hypot(dx, dy), dx, dy, j
    c = "#4f4a66"
    n = clamp(floor(b / 0.0833), 0, 5)
    r = 0.0833 * n + 0.0417
    a = atan2(qx, -qy)
    s = 0.0833 / r
    m = near(a - 0.5 * s * 0, s)
    c = mix(c, "#e9e6e6", ink(0.024 + 0.004 * noise(x, y, 0.1, 0.1, 531) - hypot(b - r, m * r)))
    return c
p    = drawn()
peb  = fbm(freq=90, octaves=3, gain=0.7, mode="ridged", seed=422)
yarn = aniso_noise(scale=(200, 60), octaves=3, gain=0.8, seed=423)
hang = fbm(freq=3, octaves=3, gain=0.4, seed=424)
dust = fbm(freq=128, octaves=3, gain=1.0, seed=425)
material(relief=0.0029, tile_size=0.06, base=surface(albedo=p.color.blur(0.0006) * (0.72 + 0.24 * peb + 0.16 * yarn + 0.1 * dust), roughness=(0.78 - 0.35 * sheen - 0.12 * peb + 0.12 * dust).clamp(0.2, 1), height=0.5 * hang + crinkle * 0.14 * peb + 0.03 * yarn))
