# Bookshelf wallpaper, 1.2 m across: painted old book spines with gilt bands and labels standing on dark shelves, trompe l oeil
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=4, out="color")
def drawn(x, y):
    j = floor(y)
    Y = y - j
    s = x * 9
    i = floor(s)
    e0, e1 = i + 0.55 * rnd(i % 36, j, 271), i + 1 + 0.55 * rnd((i + 1) % 36, j, 271)
    if s < e0:
        i = i - 1
        e0, e1 = i + 0.55 * rnd(i % 36, j, 271), e0
    if e1 - e0 > 9:
        e1 = e0 + 1
    k = i % 36
    w = (e1 - e0) / 9
    f = (s - e0) / 9 - w / 2
    u = f / (w / 2)
    l = 0.62 + 0.2 * rnd(k, j, 272)
    top = Y - (0.9 - l)
    c = mix("#231a15", "#33261d", smoothstep(Y, 0.0, 0.3))
    z = rnd(k, j, 273)
    b = mix("#5d2320", "#7d3a2a", z * 3)
    if z > 0.3:
        b = mix("#2a3d3a", "#3f5a4a", (z - 0.3) * 4)
    if z > 0.55:
        b = mix("#6b4a28", "#94693a", (z - 0.55) * 5)
    if z > 0.75:
        b = mix("#2b3348", "#46506b", (z - 0.75) * 6)
    if z > 0.92:
        b = "#c9b68c"
    b = mix(b * 0.45, b, sqrt(max(1 - u * u, 0)))
    b = mix(b, "#e0cda0", 0.25 * smoothstep(abs(u + 0.4), 0.2, 0.0))
    b = mix(b, b * 0.6, smoothstep(fbm(x, y, 0.12, 0.3, 274 + k, 5), 0.1, 0.5))
    n = 3 + floor(3 * rnd(k, j, 275))
    r = (top / l) * n
    gd = max(0.0055 - abs(near(r - 0.12, 1)) * l / n, 0.003 - abs(near(r - 0.2, 1)) * l / n)
    b = mix(b, "#c9a04e", ink(gd) * (0.55 + 0.45 * noise(x, y, 0.02, 0.02, 276)))
    lab = min(0.86 - abs(u), 0.33 - abs(r - 1.66))
    if rnd(k, j, 277) > 0.45:
        b = mix(b, mix("#7a2420", "#d9c9a0", step(0.72, rnd(k, j, 278))), ink(lab * 0.05))
        b = mix(b, "#c9a04e", ink(min(min(0.55 + 0.2 * rnd(floor(r * 9), k, 279) - abs(u), 0.022 - abs(near(r, 0.11))), lab) * 0.05))
    in_ = min(min(top + 0.02 * u * u, 0.9 - Y), w / 2 - abs(f) - 0.004)
    c = mix(c, b, ink(in_))
    c = mix(c, mix("#4a3322", "#6f4e33", 0.5 + 0.5 * noise(x, y, 0.6, 0.02, 280)), ink(Y - 0.9))
    c = mix(c, "#1e1712", 0.8 * smoothstep(Y, 0.94, 1.0))
    c = mix(c, "#a07a50", 0.8 * ink(0.006 - abs(Y - 0.906)))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=556)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=557)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=558), amount=0.04, freq=4, seed=559)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=560).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0038, tile_size=1.2, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.6 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
