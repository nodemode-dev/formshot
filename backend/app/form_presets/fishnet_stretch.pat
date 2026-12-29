# Fishnet, 5 cm across: black elastic diamonds stretched over skin, every cord twisted and tied where two meet
fluff = 0.3        # soft fibres round the threads
@helper
def cord(d, r):
    return sqrt(max(1 - (d / r) ** 2, 0))
@pixel(units=8, out="height side id twist")
def lace_(x, y):
    p, q = x + y / 2 + 0.0, x - y / 2
    a, b = p - floor(p) - 0.5, q - floor(q) - 0.5
    pull = 0.08 * cos(6.2832 * a) * cos(6.2832 * b) * 0
    k = 0.9
    r = 0.085 + 0.05 * smoothstep(abs(b), 0.3, 0)
    s = 0.085 + 0.05 * smoothstep(abs(a), 0.3, 0)
    ta, tb = cord(a, r) * 0.75, cord(b, s) * 0.75
    kn = cord(hypot(a, b), 0.2)
    t = max(max(ta, tb), kn)
    return t, 0, 1 + floor(p) % 8 + 10 * (tb > ta), 0.5 + 0.5 * sin(6.2832 * (5 * y * (0.5 + 0) + 3 * (a * (ta > tb) + b * (tb >= ta))))
w    = lace_()
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=370)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=56)
fib  = mix(aniso_noise(scale=(180, 40), octaves=2, gain=0.7, seed=788), aniso_noise(scale=(40, 180), octaves=3, gain=0.8, seed=770), w.side)
r    = tile_random(w.id, seed=219).value
on   = (w.height + 0.05 * fluff * (fuzz - 0.5)).smoothstep(0.03, 0.09)
yarn = mix("#1f1e21", "#55525a", (0.02 + 0.55 * w.height + 0.32 * fib + 0.16 * w.twist + 0.08 * r).clamp()) * (0.9 + 0.2 * fuzz)
under = mix("#c08e72", "#d9aa8c", 0.6 * soft + 0.4 * fuzz) * (1 - 0.35 * w.height.blur(0.012))
body = mix(under, yarn, on)

material(relief=0.005, tile_size=0.05, base=surface(albedo=body, roughness=mix(0.5, 0.55, on), height=(0.9 * w.height + 0.05 * fib + 0.08 * fluff * fuzz) * on))
