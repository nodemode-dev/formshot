# Children's cars print, 50 cm across: round little cars, vans and lorries driving over hilly dashed roads past trees and houses
washed = 0.2   # faded by washing
creased = 0.45   # creases from handling
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=4, out="color")
def drawn(x, y):
    y = (y - 0.13 * sin(3.14159 * x) - 0.05 * sin(1.5708 * x + 1)) % 4
    j = floor(y)
    q = 1 - 2 * (j % 2)
    X = x * q + 0.35 * j
    v = y - j
    i = floor(X)
    c = "#cfe3e2"
    u = X - i - 0.5
    n = (i + 2 * j) % 4
    g = (i * 3 + j) % 4
    c = mix(c, "#8bb48a", ink(0.09 - abs(v - 0.66) + 0.02 * sin(12.566 * X)))
    if g == 0 or g == 2:
        c = mix(c, "#7d5a40", ink(min(0.014 - abs(u + 0.36), min(v - 0.3, 0.6 - v))))
        c = mix(c, "#5f9a63", ink(0.095 - hypot(u + 0.36, v - 0.28)))
    else:
        c = mix(c, "#f0ead8", ink(min(0.085 - abs(u + 0.36), min(v - 0.36, 0.6 - v))))
        c = mix(c, "#d9654f", ink(min((v - 0.2) * 0.8 - 0.7 * abs(u + 0.36) + 0.0, 0.37 - v)))
        c = mix(c, "#5a7d9c", ink(max(abs(u + 0.36) - 0.05, abs(v - 0.44) - 0.03) * -1))
    c = mix(c, "#5b6068", ink(0.13 - abs(v - 0.8)))
    c = mix(c, "#f0ead8", ink(min(0.009 - abs(v - 0.84), 0.09 - abs(near(X, 0.3333)))))
    K = "#d9483f"
    if n == 1:
        K = "#efb93a"
    if n == 2:
        K = "#3f7fb5"
    if n == 3:
        K = "#e8843a"
    w = v - 0.66
    b = min(0.21 - abs(u - 0.1), 0.055 - abs(w))
    cab = min(0.12 - abs(u - 0.08) + 0.6 * (w + 0.05), min(-0.04 - w, w + 0.155))
    if n == 1:
        cab = min(min(u + 0.1, 0.27 - u) + 0.15 * (w + 0.05), min(-0.04 - w, w + 0.19))
    if n == 2:
        cab = max(min(min(u - 0.17, 0.3 - u), min(-0.04 - w, w + 0.14)), min(min(u + 0.11, 0.14 - u), min(-0.04 - w, w + 0.2)))
    c = mix(c, "#33373d", ink(max(b, cab) + 0.01))
    c = mix(c, K, ink(max(b, cab)))
    c = mix(c, "#e4f0ee", ink(min(cab - 0.022, min(-0.05 - w, 0.017 - abs(u - 0.085) - 9 * step(3, n + 1) * step(n, 2.5)) * -1 * 0 + min(-0.05 - w, abs(u - 0.085) - 0.01)) - 9 * step(abs(n - 2), 0.5) * step(u, 0.17)))
    for S in (-0.02, 0.22):
        c = mix(c, "#2b2d31", ink(0.05 - hypot(u - S, w - 0.06)))
        c = mix(c, "#dfe0da", ink(0.022 - hypot(u - S, w - 0.06)))
    c = mix(c, "#f7e9a4", ink(0.014 - hypot(u - 0.3, w + 0.012)))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=445)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=446)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=447)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=448).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=449).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0085, tile_size=0.5, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.88 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
