# Woven glass roving, 16 cm across: flat glassy white bundles of loose filaments in plain weave, green tint in the gaps, boat building cloth
fluff = 0.1       # soft fibres over the threads
pal = ["#dfe6e2", "#cfdad6"]
@pixel(units=16, out="color height id side twist open")
def cloth(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    up = (i + j) % 2
    wa, wb = 0.45 + 0.05 * noise(x, y, 0.3, 1.5, 831), 0.45 + 0.05 * noise(x, y, 1.5, 0.3, 832)
    ta = (abs(a) < wa) * (0.45 + 0.5 * up * cos(3.1416 * b)) * (1 - (a / 0.52) ** 4)
    tb = (abs(b) < wb) * (0.45 + 0.5 * (1 - up) * cos(3.1416 * a)) * (1 - (b / 0.52) ** 4)
    if tb > ta:
        f = b * 9 + 0.6 * noise(x, y, 2, 0.2, 833)
        return pal[1], tb, 30 + j, 1, abs(f - floor(f) - 0.5) * 2, 1
    f = a * 9 + 0.6 * noise(x, y, 0.2, 2, 834)
    return pal[0], ta, 1 + i, 0, abs(f - floor(f) - 0.5) * 2, ta > 0
w    = cloth()
fib  = mix(aniso_noise(scale=(80, 30), octaves=3, gain=0.8, seed=464), aniso_noise(scale=(30, 80), octaves=3, gain=0.8, seed=838), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=666)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=425)
r    = tile_random(w.id, seed=616).value
body = w.color * (0.45 + 0.3 * w.height + 0.4 * fib + 0.2 * w.twist + 0.08 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
body = mix("#7f9a90", body, w.open)
material(relief=0.008, tile_size=0.16, base=surface(albedo=body, roughness=0.3 + 0.25 * fib, height=(0.85 - 0.1 * fluff) * w.height + 0.1 * w.twist * w.open + 0.05 * fib))
