# Printed gyroid lattice, 5 cm across: a titanium sponge without a single straight line, smooth walls that twist through one another
wall = 0.32        # thickness of the wall (0.15 to 0.6)
@pixel(units=3, out="height g")
def form(x, y):
    u, v = x * 6.2832, y * 6.2832
    top, gg = 0, 9
    for k in range(26):
        w = 6.0 - 0.24 * k
        g = sin(u) * cos(v) + sin(v) * cos(w) + sin(w) * cos(u)
        if abs(g) < wall and top == 0:
            top, gg = 1 - k / 26 + 0.03 * (abs(g) < wall * 0.5), g
    return top, gg / wall
m    = form()
h    = m.height.blur(0.004)
fine = fbm(freq=100, octaves=4, gain=0.9, seed=876)
line = 0.5 + 0.5 * sin(h * 6.2832 * 24)
on   = m.height.smoothstep(0.02, 0.1)
tint_ = 0.3        # gold and blue heat tint
material(relief=0.3, tile_size=0.05, base=surface(albedo=mix("#3a3836", mix(mix("#989796", "#cecdca", 0.5 * fine + 0.5 * h), ramp(h, ["#8a91b4", "#b79a9a", "#cdbb8f", "#c9c7c2"]), tint_), on.pow(0.6)), metallic=on.threshold(0.3), roughness=0.34 + 0.18 * fine, height=h + 0.006 * line))
