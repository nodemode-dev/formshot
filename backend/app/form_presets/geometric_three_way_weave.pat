# Three-way interlace print, 50 cm across: flat bands in three directions passing over and under around six-sided holes, printed in olive, clay and bone
washed = 0.15   # ink lost from the raised yarns
slack = 0.4   # how loosely it hangs
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=7, out="color")
def drawn(x, y):
    x, y = (x + 0.2) % 7, (y + 0.22) % 7
    Y = y * 0.98974
    c = "#33352f"
    b, k = -1, 0
    v0, v1, v2 = Y / 0.866025, (x * 0.866025 + Y * 0.5) / 0.866025, (x * 0.866025 - Y * 0.5) / 0.866025
    d0, d1, d2 = near(v0 - 0.25, 1), near(v1 - 0.25, 1), near(v2 + 0.25, 1)
    w = 0.2
    on0, on1, on2 = step(abs(d0), w), step(abs(d1), w), step(abs(d2), w)
    t = -1
    if on0 > 0 and (on2 == 0 or on1 > 0):
        t = 0
    if on1 > 0 and on0 == 0:
        t = 1
    if on2 > 0 and on1 == 0:
        t = 2
    s = 0
    if t == 0:
        c, s = "#8a8d52", d0
    if t == 1:
        c, s = "#b9693f", d1
    if t == 2:
        c, s = "#ddd2b8", d2
    if t > -1:
        c = mix(c, "#33352f", ink(0.022 - (w - abs(s)) * 0.866))
        c = mix(c, "#f0e8d2", 0.35 * ink(0.012 - abs(abs(s) - 0.1)))
    return c
p    = drawn()
up   = aniso_noise(scale=(110, 7), octaves=4, gain=0.8, seed=134)
over = aniso_noise(scale=(7, 110), octaves=4, gain=0.8, seed=135)
slub = (0.5 * up + 0.5 * over).smoothstep(0.42, 0.7)
fuzz = fbm(freq=110, octaves=4, gain=1.0, seed=136)
hang = fbm(freq=3, octaves=4, gain=0.45, seed=137)
bare = mix("#cfc3a8", "#e4dac4", fuzz)
dye  = mix(p.color.blur(0.0008), bare, washed * (0.5 * slub + 0.25 * fuzz).clamp())
material(relief=0.0085, tile_size=0.5, base=surface(albedo=dye * (0.7 + 0.34 * (0.5 * up + 0.5 * over) + 0.22 * fuzz), roughness=0.9 - 0.08 * slub, height=slack * hang + 0.14 * slub + 0.05 * fuzz))
