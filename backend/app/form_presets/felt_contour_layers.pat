# Layered cut felt, 50 cm across: sheets of felt cut in flowing outlines and stacked like a contour map, sand to deep teal, paper-cut wall hanging
steps = 0.7        # thickness of the layers
@pixel(units=20, out="height id edge")
def layers_(x, y):
    f = 0.5 + 0.62 * fbm(x, y, 11, 11, 451, 2, 0.35)
    f = clamp(f, 0.01, 0.99) * 7
    n = floor(f)
    t = f - n
    dx = 0.5 + 0.62 * fbm(x + 0.05, y, 11, 11, 451, 2, 0.35)
    dy = 0.5 + 0.62 * fbm(x, y + 0.05, 11, 11, 451, 2, 0.35)
    g = max(hypot(dx * 7 - f, dy * 7 - f) / 0.05, 0.05)
    d = t / g
    up = (1 - t) / g
    return (n + smoothstep(d, 0, 0.09)) / 7, 1 + n, smoothstep(up, 0.8, 0.0)
k    = layers_()
mat_ = fbm(freq=30, octaves=6, gain=0.8, seed=452)
fuzz = fbm(freq=170, octaves=4, gain=1.0, seed=453)
h1   = scratches(count=2200, length=(0.02, 0.09), width=0.0008, angle_spread=180, curve=1.0, seed=454)
h2   = scratches(count=1800, length=(0.02, 0.1), width=0.0008, angle_spread=180, curve=1.0, seed=455)
tone = ramp(k.height, [(0, "#1f4a54"), (0.17, "#2f6a70"), (0.34, "#5c9390"), (0.5, "#9db8a2"), (0.67, "#d9c99b"), (0.84, "#dda468"), (1, "#c8664a")])
wool = tone * (0.62 + 0.25 * mat_ + 0.33 * fuzz) * (1 - 0.45 * k.edge)
material(relief=0.045, tile_size=0.5, base=surface(albedo=mix(mix(wool, "#e6dfd0", h1 * 0.22), tone * 0.55, h2 * 0.25), roughness=0.95, height=(0.3 + 0.7 * steps) * k.height + 0.03 * mat_ + 0.02 * fuzz + 0.012 * h1))
