# Boteh shawl print, 50 cm across: rows of upright flowering shrubs in drop shape, leaning left and right by turns, on ivory with a red band
washed = 0.25   # ink lost from the raised yarns
slack = 0.6   # how loosely it hangs
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def leaf(px, py, a, l, w):                   # pointed leaf from 0, 0 along angle a: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    return 4 * w * u * (1 - u) - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@helper
def drop(px, py, s):                         # paisley drop, tip up and bent over to the right: above 0 inside, and the way up
    t = clamp((0.62 * s - py) / (1.3 * s), 0, 1)
    d = 0.86 * s * sqrt(t) * (1 - t) ** 0.8 - abs(px - 0.52 * s * t * t * t * 1.3)
    if py < -0.68 * s:
        return -hypot(px - 0.676 * s, py + 0.68 * s) * 0.85, t
    return min(d, 0.62 * s - py) * 0.85, t
@pixel(units=4, out="color")
def drawn(x, y):
    x, y = (x + 0.2) % 4, (y + 0.1) % 4
    c = "#ebe0c6"
    j = floor(y / 2)
    Y = y - 2 * j
    q = floor(x)
    sd = 1 - 2 * ((q + j) % 2)
    px, py = (x - q - 0.5) * sd, Y - 0.92
    d, t = drop(px, py, 0.62)
    c = mix(c, "#8e2c2f", ink(d))
    c = mix(c, "#ebe0c6", ink(d - 0.018))
    u, v = px - 0.42 * t * t * t, py
    c = mix(c, "#4f6b4a", ink(min(d - 0.035, 0.009 - abs(near(u, 0.075) + 0.02 * sin(20 * v)))))
    gx, gy = near(u - 0.0375, 0.075), near(v - 0.05 * (round((u - 0.0375) / 0.075) % 2), 0.1)
    c = mix(c, "#b5403c", ink(min(d - 0.045, 0.026 - hypot(gx, gy))))
    c = mix(c, "#2f4f74", ink(min(d - 0.045, 0.02 - hypot(near(u, 0.075), near(v - 0.03, 0.1)))))
    for A in (0.5, 1.2, 1.94, 2.64):
        e, w = leaf(px, py - 0.41, A, 0.2, 0.028)
        c = mix(c, "#4f6b4a", ink(e))
    c = mix(c, "#dba646", ink(0.035 - hypot(px, py - 0.41)))
    px, py = near(x, 1), Y - 0.42
    c = mix(c, "#dba646", ink(bloom(px, py, 0.08, 6, 0.3, 0)))
    c = mix(c, "#8e2c2f", ink(0.028 - hypot(px, py)))
    e = 0.17 - abs(Y - 1.8)
    c = mix(c, "#8e2c2f", ink(e))
    c = mix(c, "#dba646", ink(0.012 - abs(e - 0.025)))
    c = mix(c, "#ebe0c6", ink(min(e, bloom(near(x, 0.5), Y - 1.8, 0.09, 6, 0.3, 0))))
    c = mix(c, "#2f4f74", ink(0.03 - hypot(near(x, 0.5), Y - 1.8)))
    c = mix(c, "#dba646", ink(min(e, 0.045 - abs(near(x - 0.25, 0.5)) * 0.6 - abs(Y - 1.8) * 0.6)))
    return c
p    = drawn()
up   = aniso_noise(scale=(120, 7), octaves=4, gain=0.8, seed=385)
over = aniso_noise(scale=(7, 120), octaves=4, gain=0.8, seed=386)
slub = (0.5 * up + 0.5 * over).smoothstep(0.42, 0.7)
fuzz = fbm(freq=110, octaves=4, gain=1.0, seed=387)
hang = fbm(freq=3, octaves=4, gain=0.45, seed=388)
bare = mix("#cfc3a8", "#e4dac4", fuzz)
dye  = mix(p.color.blur(0.0008), bare, washed * (0.5 * slub + 0.25 * fuzz).clamp())
material(relief=0.0085, tile_size=0.5, base=surface(albedo=dye * (0.7 + 0.34 * (0.5 * up + 0.5 * over) + 0.22 * fuzz), roughness=0.9 - 0.08 * slub, height=slack * hang + 0.14 * slub + 0.05 * fuzz))
