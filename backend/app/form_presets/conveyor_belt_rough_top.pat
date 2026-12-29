# Conveyor belt, rough top, 40 cm across: black rubber belt with crescent grips in rows, a vulcanised joint across, parcel dust and scuffs
dust = 0.4         # dust in the low places
depth = 0.5        # depth of the relief
@pixel(units=1, out="height id a b t")
def grips(x, y):
    q = 886
    ys = y * 10
    j = floor(ys)
    xs = x * 8 - 0.5 * (j % 2)
    i = floor(xs)
    u, v = i % 8, j % 10
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t = 0
    b2 = b + 0.55 * a * a
    s = smoothstep(abs(b2 - 0.02), 0.2, 0.08) * smoothstep(abs(a), 0.42, 0.34)
    t = s
    h = 0.25 + 0.6 * s * (0.75 + 0.25 * smoothstep(b2, -0.1, 0.12))
    return h, (1 + u + 8 * v) * (h > 0), a, b, t
@pixel(units=1, out="cut")
def joint(x, y):
    d = y - 0.5 - 0.22 * (x - 0.5) * 0 - 0.03 * (abs(2 * fract(x * 6) - 1) - 0.5)
    return smoothstep(abs(d), 0.0035, 0.0015)
p    = grips()
j_   = joint()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=894)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=905)
scr  = scratches(count=160, length=(0.05, 0.35), width=0.0016, angle=90, angle_spread=12, breakup=0.5, seed=912)
d    = ((1 - p.t) * 0.55 + 0.5 * soft + 0.3 * fine - 1.02 + 0.4 * dust).smoothstep(0, 0.3)
material(relief=0.014, tile_size=0.4, base=surface(albedo=mix(mix(mix("#28292b", "#47494c", 0.5 * p.t + 0.3 * fine + 0.2 * soft), "#94846c", d * 0.7), "#83868a", scr * p.t * 0.5),
    roughness=0.62 + 0.2 * d + 0.08 * fine, height=(p.height - 0.2 * j_ + 0.03 * fine) * (0.4 + 1.2 * depth)))
