# Snailed ratchet wheels, 5 cm across: steel winding wheels edge to edge, a spiral grain that turns with the light, square hole and slanting teeth
grain_ = 0.5       # depth of the spiral grain
@pixel(units=3, out="height id sweep r")
def form(x, y):
    i, j = floor(x), floor(y)
    dx, dy = x - i - 0.5, y - j - 0.5
    c = i % 3 + 3 * (j % 3)
    s = 1 - 2 * ((i + j) % 2)
    r, a = hypot(dx, dy), atan2(dy, dx) / 6.2832
    n = 36
    t = a * n * s + 0.5
    f = t - floor(t)
    rim = 0.452 + 0.04 * f
    e = min(rim - r, max(abs(dx * 0.92 + dy * 0.39), abs(dy * 0.92 - dx * 0.39)) - 0.055)
    w = s * a + 0.55 * sqrt(r + 0.02)
    z = 0.0
    if e > 0:
        z = 0.55 + 0.35 * smoothstep(e, 0, 0.012) - 0.12 * smoothstep(abs(r - 0.16), 0.014, 0.008) - 0.1 * smoothstep(r, 0.385, 0.395)
    k = hypot(abs(abs(dx) - 0.5), abs(abs(dy) - 0.5))
    if k < 0.12:
        z = max(z, 0.7 * smoothstep(k, 0.12, 0.105) + 0.12 * smoothstep(k, 0.105, 0.0) - 0.4 * smoothstep(abs((abs(dx) - 0.5) * 0.6 + (abs(dy) - 0.5) * 0.8), 0.018, 0.012))
        c = 20
    return z, 1 + c, w, r
m    = form()
sweep = 0.5 + 0.5 * sin(m.sweep * 6.2832 * 48)
wide = 0.5 + 0.5 * sin(m.sweep * 6.2832 * 7)
fine = fbm(freq=110, octaves=3, gain=0.9, seed=880)
on   = m.height.threshold(0.3)
soft = fbm(freq=5, octaves=7, gain=0.64, seed=887)
plate = mix("#8a6f44", "#b08f5a", 0.5 * fine + 0.5 * soft)
material(relief=0.035, tile_size=0.05, base=surface(albedo=mix(plate, mix("#a0a4a8", "#e2e4e5", (0.35 * sweep + 0.45 * wide + 0.2 * fine).clamp()), on), metallic=1, roughness=mix(0.42, 0.14 + 0.16 * sweep + 0.06 * soft, on), height=m.height + 0.02 * grain_ * sweep * on + 0.01 * fine))
