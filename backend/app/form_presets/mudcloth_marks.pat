# Mud-dyed cotton, white marks, 60 cm across: hand-painted rows of zigzags, crosses, ticks, dots and arrows left pale in earth-black mud dye
washed = 0.2   # ink lost from the raised yarns
slack = 0.5   # how loosely it hangs
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=8, out="color")
def drawn(x, y):
    x, y = (x + 0.2) % 8, (y + 0.4) % 8
    X, Y = x + 0.05 * noise(x, y, 0.7, 0.7, 321), y + 0.06 * noise(x, y, 0.7, 0.7, 322)
    j = floor(Y) 
    v = Y - j - 0.5
    n = j % 8
    t = 0.04 + 0.018 * noise(x, y, 0.25, 0.25, 323)
    d = -1
    if n == 0 or n == 5:
        d = t - 0.7 * abs(v - 0.6 * abs(near(X, 1)) + 0.15) 
        d = max(d, t - 0.7 * abs(v - 0.6 * abs(near(X, 1)) + 0.33))
    if n == 1:
        px = near(X, 0.8)
        d = min(t - min(abs(px + v), abs(px - v)) * 0.7, 0.27 - abs(v))
    if n == 2:
        d = min(t - abs(near(X + 0.35 * v, 0.2)), 0.3 - abs(v))
    if n == 3:
        px = near(X, 1)
        d = max(t - abs(hypot(px, v) - 0.26), 0.07 - hypot(px, v))
        d = max(d, 0.06 - hypot(near(X - 0.5, 1), v))
    if n == 4:
        px = near(X, 0.5)
        d = min(t - 0.7 * abs(px - 0.45 * abs(v) + 0.08), 0.28 - abs(v))
    if n == 6:
        d = 0.062 - hypot(near(X, 0.25), abs(v) - 0.13)
    if n == 7:
        px = near(X, 1)
        m = max(abs(px), abs(v))
        d = max(t - abs(m - 0.3), t - abs(m - 0.13))
        d = max(d, min(t - abs(near(X - 0.5, 1)), 0.3 - abs(v)))
    d = max(d, 0.032 + 0.01 * noise(x, y, 0.3, 0.3, 324) - abs(near(Y, 1)))
    c = mix("#2f2621", "#4a382b", smoothstep(fbm(x, y, 1.5, 1.5, 325, 6), -0.2, 0.6))
    g = smoothstep(d + 0.012 * noise(x, y, 0.08, 0.08, 326), -0.02, 0.025)
    c = mix(c, "#d9ccb0", g * (0.82 + 0.15 * noise(x, y, 0.2, 0.2, 327)))
    return c
p    = drawn()
up   = aniso_noise(scale=(54, 7), octaves=4, gain=0.8, seed=654)
over = aniso_noise(scale=(7, 54), octaves=4, gain=0.8, seed=655)
slub = (0.5 * up + 0.5 * over).smoothstep(0.42, 0.7)
fuzz = fbm(freq=110, octaves=4, gain=1.0, seed=656)
hang = fbm(freq=3, octaves=4, gain=0.45, seed=657)
bare = mix("#cfc3a8", "#e4dac4", fuzz)
dye  = mix(p.color.blur(0.0008), bare, washed * (0.5 * slub + 0.25 * fuzz).clamp())
material(relief=0.0093, tile_size=0.6, base=surface(albedo=dye * (0.7 + 0.34 * (0.5 * up + 0.5 * over) + 0.22 * fuzz), roughness=0.9 - 0.08 * slub, height=slack * hang + 0.14 * slub + 0.05 * fuzz))
