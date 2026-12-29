# Wire-arc printed steel, 12 cm across: a wall built of weld bead on weld bead, swelling and sagging, blue and straw where the heat stayed
heat = 0.5         # colour left by the arc
@pixel(units=5, out="height id t rip")
def form(x, y):
    q = y + 0.16 * noise(x, y, 1.4, 3, 136) + 0.05 * noise(x, y, 0.45, 2, 143)
    j = floor(q)
    v = (q - j - 0.5) * 2
    c = (j + 5) % 5
    p = x * 9 + 5 * rnd(c, 1, 150) + 0.55 * v * v
    f = p - floor(p)
    z = 0.4 + 0.5 * sqrt(max(1 - v * v * 0.92, 0)) + 0.12 * noise(x + 5 * rnd(c, 2, 157), y, 0.8, 4, 164)
    return z + 0.05 * f, 1 + c, v, f
m    = form()
r    = tile_random(m.id, seed=171).value
drop = scatter(count=46, size=0.011, scale=(0.3, 1), profile="dome", softness=1, seed=178)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=185)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=192)
t    = (0.5 * r + 0.8 * soft + 0.12 * m.t - 0.2).clamp()
tint = ramp(t, [(0.1, "#a4a6a7"), (0.32, "#c7b283"), (0.45, "#a97f7c"), (0.55, "#7f7fae"), (0.68, "#87a5bd"), (0.85, "#a9abaa")])
material(relief=0.055, tile_size=0.12, base=surface(albedo=mix(mix("#9a9c9e", "#c6c8c9", fine), tint, 0.4 + heat) * (0.75 + 0.3 * m.rip + 0.1 * fine), metallic=1, roughness=0.26 + 0.14 * fine + 0.12 * (1 - m.rip), height=m.height + 0.18 * drop.height + 0.02 * fine))
