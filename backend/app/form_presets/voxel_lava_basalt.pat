# Voxel lava, 8 m across: black cubes at different depths with glowing cubes of orange and yellow running between them
@helper
def top(i, j):
    a, b = i % 24, j % 24
    return floor(5 * clamp(0.15 + 1.5 * abs(noise(a + 0.5, b + 0.5, 9, 9, 691)) + 0.3 * rnd(a, b, 692), 0, 0.99)) / 5
@pixel(units=24, out="height id side a b")
def vox(x, y):
    x, y = x + 0.5, y + 0.5
    i, j = floor(x), floor(y)
    t = top(i, j)
    a, b = x - i, y - j
    s = 0
    s = max(s, (top(i - 1, j) > t) * smoothstep(a, 0.35, 0.0))
    s = max(s, (top(i, j - 1) > t) * smoothstep(b, 0.35, 0.0))
    l = max((top(i - 1, j) < t) * smoothstep(a, 0.09, 0.05), (top(i, j - 1) < t) * smoothstep(b, 0.09, 0.05))
    return t, 1 + i % 24 + 24 * (j % 24), s, l, max(abs(a - 0.5), abs(b - 0.5))
s    = vox()
heat = 0.6         # brightness of the lava
r    = tile_random(s.id, seed=693).value
px   = worley(scale=192, jitter=0, metric="chebyshev", seed=694)
pr   = tile_random(px.id, seed=695).value
lava = (0.3 - s.height).smoothstep(0, 0.001)
hot  = ramp((0.45 * r + 0.45 * pr + 0.4 * (0.2 - s.height)), [(0, "#cc3414"), (0.25, "#ea6418"), (0.5, "#f59a2a"), (0.72, "#f7d65a")], interpolation="constant")
rock = mix("#34323a", "#575462", 0.5 * r + 0.5 * pr)
rock = mix(rock, "#c8502a", (0.5 - s.height).smoothstep(0, 0.02) * (1 - lava) * s.b.smoothstep(0.32, 0.44) * 0.8)
material(relief=0.06, tile_size=8.0, base=surface(albedo=mix(rock, hot, lava), roughness=mix(0.8 + 0.1 * pr, 0.45, lava), height=s.height + 0.02 * pr - 0.03 * s.b.smoothstep(0.44, 0.49), emissive=hot * lava * (0.4 + 3 * heat)))
