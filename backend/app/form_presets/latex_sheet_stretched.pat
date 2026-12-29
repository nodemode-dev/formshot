# Stretched latex, 30 cm across: thin translucent rubber pulled tight between points, sharp folds running out, pearly amber
pull = 0.5         # strength of the folds
depth = 0.5        # depth of the relief
@pixel(units=1, out="fold near")
def tension(x, y):
    s, n = 0, 9
    for k in range(7):
        dx, dy = x - rnd(k, 1, 574), y - rnd(k, 2, 585)
        dx -= round(dx)
        dy -= round(dy)
        d = hypot(dx, dy)
        an = atan2(dy, dx)
        w = max(0, 1 - d / 0.46) ** 1.5
        m = 5 + floor(5 * rnd(k, 3, 592))
        s += w * (1 - abs(sin(an * m * 0.5 * 2 / 2 * 1.0 + 6 * rnd(k, 4, 3) + 0 * d))) ** 3 * smoothstep(d, 0.0, 0.05)
        n = min(n, d)
    return s, n
p    = tension()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=601)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=609)
st   = fbm(freq=5, octaves=2, gain=0.4, seed=620)
pin_ = p.near.smoothstep(0.022, 0.012)
material(relief=0.035, tile_size=0.3, base=surface(albedo=mix(ramp(0.5 * st + 0.5 * p.fold + 0.1 * fine, [(0.1, "#b97f45"), (0.45, "#d9a86c"), (0.8, "#edcf9f"), (1, "#f0e2c4")]), "#6d737a", pin_),
    roughness=0.22 + 0.14 * soft, height=((0.3 + 0.7 * pull) * p.fold + 0.4 * st + 0.25 * p.near.smoothstep(0.1, 0.0) + 0.05 * pin_) * (0.4 + 1.2 * depth)))
