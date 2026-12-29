# 3D print infill, gyroid, 6 cm across: half-finished print with wavy gyroid walls of glossy teal filament over a dark first layer
wall_ = 0.4        # wall thickness
depth = 0.5        # depth of the relief
@pixel(units=6, out="wall low side")
def gyroid(x, y):
    a, b = x * 6.2832, y * 6.2832
    best, lo = 0, 0
    for k in range(3):
        z = 0.5 + 0.55 * k
        g = sin(a) * cos(b) + sin(b) * cos(z) + sin(z) * cos(a)
        gx = 6.2832 * (cos(a) * cos(b) - sin(z) * sin(a))
        gy = 6.2832 * (cos(b) * cos(z) - sin(a) * sin(b))
        d = abs(g) / max(hypot(gx, gy), 1.2)
        w = 0.035 + 0.05 * wall_
        h = sqrt(max(1 - (d / w) ** 2, 0)) * 0.25 + (d < w) * (0.7 - 0.22 * k)
        if h > best:
            best, lo = h, k
    return best, lo, 0
p    = gyroid()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=745)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=752)
lay  = waves(shape="sine", freq=(48, 48))
on   = p.wall.smoothstep(0.02, 0.15)
col  = mix("#1f8a86", "#4fc0b5", 0.6 * p.wall + 0.2 * soft + 0.2 * fine) * (1 - 0.13 * p.low)
material(relief=0.03, tile_size=0.06, base=surface(albedo=mix(mix("#10393a", "#1b4c4b", lay), col, on),
    roughness=mix(0.5, 0.24 + 0.14 * fine, on), height=(mix(0.03 * lay, p.wall, on)) * (0.4 + 1.2 * depth)))
