# Halftone shading, 60 cm across: printed dots that swell from pinpoints to solid ink over folds of flat yellow, coral and blue
dots = 40          # dots across (24 to 60)
f    = warp(fbm(freq=2, octaves=2, gain=0.35, seed=561), amount=0.05, freq=3, octaves=1, seed=562).levels(0.3, 0.7)
@pixel(units=1, out="ink key")
def print_(x, y):
    n = round(dots / 2) * 2
    u, v = (x + y) * n / 2, (x - y) * n / 2
    a, b = u - floor(u) - 0.5, v - floor(v) - 0.5
    t = f(x, y)
    s = abs(t * 3 - floor(t * 3))
    r = 0.12 + 0.62 * s
    u2, v2 = x * n, y * n
    e = 0.14 * noise(x, y, 0.004, 0.004, 563)
    return smoothstep(hypot(a, b) + 0.06 * e, r, r - 0.07), smoothstep(min(abs(t * 3 - 1), abs(t * 3 - 2)), 0.035, 0.02)
s    = print_()
zone = ramp(f, [(0, "#f0cb4a"), (0.333, "#ea6a52"), (0.667, "#3f8fc4")], interpolation="constant")
ink  = ramp(f, [(0, "#ea6a52"), (0.333, "#3b4a90"), (0.667, "#262a4c")], interpolation="constant")
fine = fbm(freq=100, octaves=3, gain=0.85, seed=564)
col  = mix(mix(zone, ink, s.ink * (fine * 1.2 + 0.5).clamp()), "#25252c", s.key)
material(relief=0.0008, tile_size=0.6, base=surface(albedo=col * (0.9 + 0.18 * fine), roughness=0.62 + 0.14 * fine - 0.12 * s.ink, height=0.4 + 0.35 * fine + 0.2 * s.ink))
