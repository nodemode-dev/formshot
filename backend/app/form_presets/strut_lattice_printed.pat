# Printed strut lattice, 6 cm across: steel octet truss, round struts crossing at little knots, a second storey showing below
bar = 0.085        # thickness of the struts (0.05 to 0.13)
@pixel(units=4, out="height layer id")
def form(x, y):
    best, la, me = 0, 2, 0
    for k in range(2):
        a, b = x + 0.5 * k, y + 0.5 * k
        i, j = floor(a), floor(b)
        u, v = a - i, b - j
        top = 1 - 0.5 * k
        w = bar * (1 + 0.15 * noise(x, y, 0.3, 0.3, 397))
        for q in range(4):
            if q == 0:
                d, s = abs(u - v) * 0.7071, 1 - 0.55 * (1 - abs(2 * u - 1))
            elif q == 1:
                d, s = abs(u + v - 1) * 0.7071, 1 - 0.55 * (1 - abs(2 * u - 1))
            elif q == 2:
                d, s = min(u, 1 - u), 1
            else:
                d, s = min(v, 1 - v), 1
            if d < w:
                z = top - 0.4 * (1 - s) + 0.1 * sqrt(1 - (d / w) ** 2) - 0.1
                if z > best:
                    best, la, me = z, k, 1 + q + 4 * (i % 4) + 16 * (j % 4)
        r = hypot(min(u, 1 - u), min(v, 1 - v))
        if r < w * 1.7:
            z = top + 0.14 * sqrt(1 - (r / w / 1.7) ** 2) - 0.1
            if z > best:
                best, la, me = z, k, 90
    return best, la / 2, me
m    = form()
r    = tile_random(m.id, seed=404).value
fine = fbm(freq=100, octaves=4, gain=0.9, seed=411)
grain_ = scatter(count=1500, size=0.004, scale=(0.4, 1), softness=1, seed=418)
on   = m.height.threshold(0.1)
rough_ = 0.5       # grit left by the print
material(relief=0.2, tile_size=0.06, base=surface(albedo=mix("#292a2c", mix("#a7a9ab", "#d3d4d5", 0.5 * fine + 0.3 * r + 0.2 * grain_.height) * (1 - 0.5 * m.layer), on), metallic=on, roughness=0.36 + 0.2 * fine, height=m.height + 0.03 * rough_ * grain_.height))
