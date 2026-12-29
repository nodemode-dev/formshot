# Splinter camouflage, 70 cm across: sharp straight-edged shards of green and brown on field grey, crossed by short rain strokes
washed = 0.3   # ink lost from the raised yarns
slack = 0.8   # how loosely it hangs
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=1, out="color")
def drawn(x, y):
    c = "#a3a48b"
    u, v = x + 0.4 * y, y
    d, w = cells(x, y, 0.21, 551)
    if w > 0.55:
        c = "#5f7150"
    d, z = cells(y, x, 0.17, 552)
    if z > 0.62:
        c = "#6b4b36"
    d, q = cells(x, y, 0.08, 553)
    if q > 0.9:
        c = "#5f7150"
    if q < 0.06:
        c = "#a3a48b"
    i = floor((x + 0.2 * y * 0) * 70)
    k = i % 70
    l = near(y - rnd(k, 1, 554), 1)
    c = mix(c, "#3f4a3c", ink(min(0.0018 - abs(x - (i + 0.5) / 70), 0.05 + 0.07 * rnd(k, 2, 554) - abs(l)) - 9 * step(rnd(k, 3, 554), 0.25)))
    l = near(y - rnd(k, 5, 554), 1)
    c = mix(c, "#3f4a3c", ink(min(0.0018 - abs(x - (i + 0.5) / 70), 0.04 + 0.05 * rnd(k, 6, 554) - abs(l)) - 9 * step(rnd(k, 7, 554), 0.4)))
    return c
p    = drawn()
up   = aniso_noise(scale=(120, 7), octaves=4, gain=0.8, seed=630)
over = aniso_noise(scale=(7, 120), octaves=4, gain=0.8, seed=631)
slub = (0.5 * up + 0.5 * over).smoothstep(0.42, 0.7)
fuzz = fbm(freq=110, octaves=4, gain=1.0, seed=632)
hang = fbm(freq=3, octaves=4, gain=0.45, seed=633)
bare = mix("#cfc3a8", "#e4dac4", fuzz)
dye  = mix(p.color.blur(0.0008), bare, washed * (0.5 * slub + 0.25 * fuzz).clamp())
material(relief=0.01, tile_size=0.7, base=surface(albedo=dye * (0.7 + 0.34 * (0.5 * up + 0.5 * over) + 0.22 * fuzz), roughness=0.9 - 0.08 * slub, height=slack * hang + 0.14 * slub + 0.05 * fuzz))
