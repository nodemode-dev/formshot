# Raised-button grip plate, 20 cm across: galvanised safety tread, big drain holes pressed down and small serrated buttons pressed up between
worn = 0.4         # wear on the buttons
@pixel(units=5, out="height kind id")
def form(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    r = hypot(a, b)
    z = 0.45 - 0.3 * smoothstep(r, 0.4, 0.27)
    k = 0
    if r < 0.24:
        z, k = 0, 2
    u, v = x - round(x), y - round(y)
    q = hypot(u, v)
    t = atan2(v, u) / 6.2832 * 8
    e = 0.17 + 0.02 * cos(6.2832 * t)
    if q < 0.3:
        z = max(z, 0.45 + 0.5 * smoothstep(q, e + 0.05, e - 0.05) - 0.5 * smoothstep(q, 0.1, 0.075))
        if q < 0.07:
            z, k = 0, 2
        elif q < e:
            k = 1
    return z, k, 1 + round(x) % 5 + 5 * (round(y) % 5)
m    = form()
open_ = (m.kind == 2)
r    = tile_random(m.id, seed=674).value
w    = worley(scale=22, bend=0.35, seed=681)
sp   = tile_random(w.id, seed=688).value
soft = fbm(freq=6, octaves=8, gain=0.68, seed=695)
rub  = m.height.smoothstep(0.85, 0.95) * (soft + 0.2 * r - 0.6 + 0.6 * worn).smoothstep(0, 0.2)
material(relief=0.05, tile_size=0.2, base=surface(albedo=mix(mix("#90969a", "#bfc4c7", 0.6 * sp + 0.4 * soft), "#e2e4e5", rub), metallic=1 - open_, roughness=0.34 + 0.14 * sp + 0.1 * soft - 0.15 * rub, height=m.height + 0.008 * sp, opacity=1 - open_))
