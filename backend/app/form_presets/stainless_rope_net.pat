# Stainless rope net, 30 cm across: steel cable netting for a balustrade, laid strands meeting in pressed ferrules, open diamonds
shine = 0.6        # polish of the ferrules
@pixel(units=4, out="height solid kind")
def form(x, y):
    best, so, kd = 0, 0, 0
    a = x - floor(x)
    amp = 0.21
    for k in range(4):
        j = floor(y * 2) + k - 1
        s = 1 - 2 * (abs(j) % 2)
        u = x - round(x)
        tri = 0.25 - abs(x - floor(x) - 0.5)
        c = (j + 0.5) / 2 - s * clamp(tri * 1.06, -amp, amp)
        d = (y - c) * 0.8 / 0.036
        if abs(d) < 1:
            t = x * 14 + d * 0.5 * s
            z = 0.35 + 0.3 * sqrt(1 - d * d) + 0.07 * abs(2 * (t - floor(t)) - 1)
            if z > best:
                best, so = z, 1
    for m in range(2):
        for n in range(3):
            i, j = floor(x * 2) + m, floor(y) + n - 1
            cy = j + 0.5 * (abs(i) % 2)
            dx, dy = x - i / 2, y - cy
            e = box(dx, dy, 0.085, 0.066, 0.02)
            if e < 0:
                z = 0.5 + 0.4 * sqrt(max(1 - (dy / 0.07) ** 2, 0)) * smoothstep(-e, 0, 0.012) - 0.06 * smoothstep(abs(abs(dx) - 0.035), 0.012, 0.004)
                if z > best:
                    best, so, kd = z, 1, 1
    return best, so, kd
m    = form()
fine = fbm(freq=100, octaves=3, gain=0.9, seed=910)
soft = fbm(freq=6, octaves=7, gain=0.65, seed=917)
material(relief=0.045, tile_size=0.3, base=surface(albedo=mix("#a2a5a7", "#dadcdd", 0.4 * fine + 0.3 * soft + 0.3 * m.kind), metallic=m.solid.threshold(0.5), roughness=0.32 - 0.2 * shine * m.kind + 0.12 * fine + 0.08 * soft, height=m.height, opacity=m.solid))
