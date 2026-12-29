# Folded paper, Miura fold, 24 cm across: sheet pleated into tilted parallelograms that open and shut together, crisp creases, pale blue
crease = 0.4       # whitened creases
depth = 0.5        # depth of the relief
@pixel(units=6, out="height line_ id")
def miura(x, y):
    y = y + 0.4
    k = floor(y)
    f = y - k
    tri = 1 - abs(2 * fract(y / 2) - 1)
    u = x * 1.3333 + 0.55 * tri
    i = floor(u)
    a = u - i
    m = i % 2
    ridge = a if m < 0.5 else 1 - a
    h = 0.85 * ridge + 0.32 * (f if k % 2 > 0.5 else 1 - f)
    e = min(min(a, 1 - a), min(f, 1 - f))
    return h, smoothstep(e, 0.03, 0.0), 1 + m + 2 * (k % 2)
p    = miura()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=712)
fine = fbm(freq=110, octaves=4, gain=0.9, seed=721)
fib  = scratches(count=3000, length=(0.004, 0.016), width=0.0009, angle_spread=180, curve=0.5, seed=729)
material(relief=0.045, tile_size=0.24, base=surface(albedo=mix(mix("#8fb3c4", "#bcd6de", 0.4 * fine + 0.3 * soft + 0.3 * fib), "#e9f0f0", p.line_ * (0.2 + 0.6 * crease)),
    roughness=0.8 + 0.1 * fine, height=(0.8 * p.height + 0.004 * fine) * (0.4 + 1.2 * depth)))
