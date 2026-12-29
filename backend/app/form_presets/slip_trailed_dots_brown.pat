# Slip-trailed earthenware, 22 cm across: cream dots and waves squeezed from a horn onto brown glaze, raised and glossy, rows growing and shrinking
high = 0.6         # how high the slip stands
depth = 0.5        # depth of the relief
@pixel(units=6, out="slip kind")
def trail(x, y):
    j = floor(y)
    f = y - j - 0.5
    m = j % 6
    if m == 0 or m == 3:
        c = 0.2 * sin(x * 6.2832 + (m > 1) * 3.14)
        sl = 0.2 * 6.2832 * cos(x * 6.2832 + (m > 1) * 3.14)
        d = abs(f - c) / sqrt(1 + sl * sl) + 0.012 * noise(x, y, 0.25, 0.25, 213)
        dt = hypot(fract(x) - 0.25 - 0.5 * (f < 0) * 1.0 + 0.0, abs(f) - 0.2)
        e = max(sqrt(max(1 - (d / 0.075) ** 2, 0)), 0)
        g = hypot(fract(x + (0.25 if (f > 0) == (m < 1) else 0.75)) - 0.5, abs(f) - 0.23) / 0.075
        return max(e, sqrt(max(1 - g * g, 0))), 1
    n = 3 if m % 3 == 1 else 5
    i = floor(x * n)
    px = (fract(x * n) - 0.5) / n + 0.02 * (rnd(i, j % 6, 223) - 0.5)
    py = f + 0.03 * (rnd(i, j % 6, 233) - 0.5)
    r = (0.135 if n < 4 else 0.075) * (0.9 + 0.2 * rnd(i, j % 6, 243))
    d = hypot(px, py)
    h = sqrt(max(1 - (d / r) ** 2, 0))
    k = 0
    if n < 4:
        k = smoothstep(d, 0.06, 0.05)
        h = max(h, sqrt(max(1 - ((d - 0.21) / 0.03) ** 2, 0)) * 0.7)
        for q in range(2):
            h = max(h, 0)
    return h, 1 + k
p    = trail()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=253)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=263)
on   = p.slip.smoothstep(0.02, 0.25)
material(relief=0.018, tile_size=0.22, base=surface(albedo=mix(ramp(0.6 * soft + 0.4 * fine, [(0.2, "#4b2613"), (0.55, "#743c1b"), (0.9, "#97562a")]), mix(mix("#dfc28a", "#efdfb8", p.slip), "#7c9a4e", (p.kind - 1).clamp() * 0.85), on),
    roughness=0.12 + 0.1 * soft, height=(0.2 + 0.1 * soft + (0.25 + 0.6 * high) * p.slip) * (0.4 + 1.2 * depth)))
