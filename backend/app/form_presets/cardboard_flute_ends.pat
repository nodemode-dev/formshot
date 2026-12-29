# Stacked cardboard, cut edges, 12 cm across: corrugated board seen from the side, waves of brown paper between flat liners, single and double wall
crushed = 0.3      # flutes pressed out of shape
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=10, out="wall id deep")
def ends(x, y):
    j = floor(y)
    f = y - j
    m = j % 10
    n = 10 + 4 * floor(3 * rnd(m, 1, 155))
    amp = 0.36 * (1 - 0.45 * crushed * (0.5 + 0.5 * noise(x, y, 2.2, 9, 162)) * rnd(m, 5, 3))
    ph = 6.2832 * rnd(m, 2, 171)
    q = x * 0.62832 * n + ph + 0.5 * crushed * noise(x, y, 1.1, 9, 179)
    c = 0.5 + amp * sin(q)
    sl = amp * 0.62832 * n * cos(q)
    d = abs(f - c) / sqrt(1 + sl * sl)
    l = min(f, 1 - f) + 0.012 * noise(x, y, 0.4, 0.2, 190)
    w = max(smoothstep(d, 0.055, 0.035), smoothstep(l, 0.085, 0.06))
    return w, 1 + m, smoothstep(min(d - 0.045, l - 0.075), 0, 0.2)
p    = ends()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=197)
fine = fbm(freq=110, octaves=4, gain=0.9, seed=206)
r    = tile_random(p.id, seed=214).value
fray = aniso_noise(scale=(170, 60), octaves=3, gain=0.8, seed=225)
material(relief=0.035, tile_size=0.12, base=surface(albedo=(mix(mix("#6b4a2b", "#33220f", p.deep), mix("#a67b4c", "#d3ac7b", 0.4 * r + 0.4 * fray + 0.2 * soft), p.wall)) * (1 - 0.4 * vary * tile_random(p.id, seed=232).value),
    roughness=0.9 + 0.05 * fine, height=(mix(0.35 - 0.35 * p.deep, 0.85 + 0.12 * fray + 0.05 * r, p.wall)) * (0.4 + 1.2 * depth)))
