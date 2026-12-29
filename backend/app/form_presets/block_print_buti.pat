# Hand block print, flower sprays, 50 cm across: rows of stamped flower sprays in madder and indigo, colours a little out of register on natural cotton
washed = 0.35   # ink lost from the raised yarns
slack = 0.3   # how loosely it hangs
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@helper
def bend(d, slope):                          # distance to a curve from its height and its slope
    return abs(d) / sqrt(1 + slope * slope)
@helper
def frond(px, py, a, l, w, b):               # leaf along angle a that bows sideways by b: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    v -= 4 * b * u * u
    return 5.2 * w * u * max(1 - u, 0) ** 0.75 - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
@pixel(units=4, out="color")
def drawn(x, y):
    q = floor(x)
    j = floor(y + 0.5 * (q % 2)) 
    k = j % 4
    ox, oy = 0.05 * (rnd(q, k, 401) - 0.5), 0.05 * (rnd(q, k, 402) - 0.5)
    px, py = x - q - 0.5 - ox, y + 0.5 * (q % 2) - j - 0.5 - oy
    mx, my = px - 0.014, py + 0.012
    c = "#e6dcc2"
    b = 0.7 + 0.5 * noise(x, y, 0.12, 0.12, 403) + 0.25 * rnd(q, k, 404)
    I = mix("#6b86a0", "#2b4468", clamp(b, 0, 1))
    M = mix("#d08a72", "#a63c30", clamp(b + 0.1, 0, 1))
    s = abs(px)
    for X, Y, A, L, W in ((0, 0.4, -0.35, 0.3, 0.05), (0, 0.33, -0.75, 0.27, 0.045), (0, 0.22, -0.95, 0.22, 0.04)):
        d, v = frond(s - X, py - Y, A, L, W, -0.03)
        c = mix(c, I, ink(max(-0.01 - abs(v), 0) + min(d, abs(v) - 0.006)))
    c = mix(c, I, ink(min(0.011 - s, min(py + 0.2, 0.42 - py))))
    c = mix(c, I, ink(0.01 - bend(s - 0.9 * (0.18 - py) ** 1.6 - 0.02, 0.7) - 9 * step(0.18, py) - 9 * step(py, -0.12)))
    c = mix(c, M, ink(bloom(mx, my + 0.26, 0.135, 7, 0.32, 0.2)))
    c = mix(c, "#e6dcc2", ink(0.05 - hypot(mx, my + 0.26)))
    c = mix(c, I, ink(0.028 - hypot(px, py + 0.26)))
    c = mix(c, M, ink(bloom(abs(mx) - 0.24, my + 0.08, 0.08, 5, 0.34, 0.3)))
    c = mix(c, I, ink(0.02 - hypot(s - 0.24, py + 0.08)))
    c = mix(c, M, ink(0.022 - hypot(near(x - 0.0, 1), near(y + 0.5 * (round(x) % 2) * 0, 0.25))))
    return c
p    = drawn()
up   = aniso_noise(scale=(70, 7), octaves=4, gain=0.8, seed=725)
over = aniso_noise(scale=(7, 70), octaves=4, gain=0.8, seed=726)
slub = (0.5 * up + 0.5 * over).smoothstep(0.42, 0.7)
fuzz = fbm(freq=110, octaves=4, gain=1.0, seed=727)
hang = fbm(freq=3, octaves=4, gain=0.45, seed=728)
bare = mix("#cfc3a8", "#e4dac4", fuzz)
dye  = mix(p.color.blur(0.0008), bare, washed * (0.5 * slub + 0.25 * fuzz).clamp())
material(relief=0.0085, tile_size=0.5, base=surface(albedo=dye * (0.7 + 0.34 * (0.5 * up + 0.5 * over) + 0.22 * fuzz), roughness=0.9 - 0.08 * slub, height=slack * hang + 0.14 * slub + 0.05 * fuzz))
