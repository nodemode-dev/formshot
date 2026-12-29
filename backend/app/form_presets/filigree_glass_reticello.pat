# Filigree glass, 12 cm across: white threads twisted both ways inside clear glass into a fine net, one tiny bubble in every mesh
fine_ = 0.5        # thickness of the threads
depth = 0.5        # depth of the relief
@pixel(units=12, out="thr bub mid")
def net(x, y):
    u = x + y + 0.5 * sin(0.5236 * (x - y)) + 0.1 * noise(x, y, 4, 4, 448)
    v = x - y + 0.5 * sin(0.5236 * (x + y) + 1) + 0.1 * noise(x, y, 4, 4, 458)
    a, b = u - floor(u) - 0.5, v - floor(v) - 0.5
    w = 0.045 + 0.06 * fine_
    t = max(sqrt(max(1 - (a / w) ** 2, 0)), sqrt(max(1 - (b / w) ** 2, 0)))
    c, d = abs(a) - 0.5, abs(b) - 0.5
    q = hypot(c, d) / 0.15
    return t, sqrt(max(1 - q * q, 0)), 0.5 + 0.5 * sin(1.0472 * x)
p    = net()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=468)
material(relief=0.008, tile_size=0.12, base=surface(albedo=mix(mix(mix("#6fa9b4", "#b5dbde", 0.6 * soft + 0.4 * p.mid), "#f0f0ec", p.thr.smoothstep(0.1, 0.5)), "#e4f2f2", p.bub * 0.7),
    roughness=0.05 + 0.04 * soft, height=(0.4 + 0.3 * p.thr + 0.3 * p.bub + 0.25 * soft) * (0.4 + 1.2 * depth)))
