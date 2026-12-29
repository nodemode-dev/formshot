# Engine-turned basket work, 4 cm across: gold cut with bundles of wavy lines, straight blocks changing direction like plaited straw
depth = 0.5        # depth of the cuts
@pixel(units=6, out="line sw id e")
def form(x, y):
    x, y = (x + 0.45) % 6, (y + 0.45) % 6
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    s = (i + j) % 2
    if s > 0.5:
        a, b = b, a
    t = (b + 0.03 * sin(a * 12.566)) * 7
    f = abs(2 * fract(t) - 1)
    return f, 1 - 4 * a * a, 1 + i + 6 * j, 0.5 - max(abs(a), abs(b))
m    = form()
r    = tile_random(m.id, seed=257).value
fine = fbm(freq=100, octaves=3, gain=0.9, seed=264)
soft = fbm(freq=5, octaves=7, gain=0.65, seed=271)
wear = 0.3         # softening from the pocket
film = soft.smoothstep(0.48, 0.72) * wear
material(relief=0.022, tile_size=0.04, base=surface(albedo=mix(mix("#cb9a48", "#f8dfa2", (0.55 * m.line + 0.35 * m.sw + 0.1 * r).clamp()), "#a87c42", film * 0.6), metallic=1, roughness=0.1 + 0.14 * (1 - m.line) + 0.2 * film + 0.04 * fine, height=0.55 * m.sw + 0.22 * depth * m.line - 0.2 * (0.03 - m.e).smoothstep(0, 0.03)))
