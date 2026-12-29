# Waterjet-cut plate edges, 20 cm across: thick plates stacked on their sides, smooth at the top of each cut, striations dragging back towards the bottom
drag = 0.6         # how far the striations lag behind
@pixel(units=4, out="height id t lag")
def form(x, y):
    x, y = x, (y + 0.4) % 4
    j = floor(y)
    t = y - j
    me = 1 + j
    s = 1 - 2 * (j % 2)
    p = (x + 0.12 * noise(x, y, 0.7, 2, 96) * t + s * drag * 0.7 * t * t) * 9 + 0.6 * noise(x, y, 0.4, 3, 103) + rnd(j, 1, 110)
    w = abs(2 * (p - floor(p)) - 1)
    e = min(t, 1 - t)
    z = 0.75 + 0.1 * rnd(j, 2, 117) + 0.2 * smoothstep(t, 0.25, 1) * (w - 0.5)
    z -= 0.75 * smoothstep(e, 0.03, 0.008) + 0.1 * smoothstep(t, 0.1, 0.0)
    return z, me, t, w
m    = form()
grit = fbm(freq=120, octaves=4, gain=0.95, seed=124)
soft = fbm(freq=6, octaves=8, gain=0.68, seed=131)
r    = tile_random(m.id, seed=138).value
gap  = (0.3 - m.height).smoothstep(0, 0.15)
rust = 0.3         # flash rust
red  = (soft + 0.2 * m.t - 0.8 + 0.3 * rust).smoothstep(0, 0.1)
material(relief=0.03, tile_size=0.2, base=surface(albedo=mix(mix(mix("#94979a", "#c5c7c8", 0.4 * grit + 0.3 * m.lag * m.t + 0.3 * r), "#9a6a48", red * 0.7), "#2b2a29", gap), metallic=1 - gap.threshold(0.5), roughness=0.4 + 0.18 * grit + 0.12 * m.t + 0.2 * red, height=m.height + 0.05 * grit))
