# Voxel grass land, 16 m across: stepped meadow of cubes in many greens, dirt showing on the steps, shade under every ledge, single flower cubes
@helper
def top(i, j):
    a, b = i % 32, j % 32
    return floor(6 * clamp(0.5 + 0.55 * noise(a + 0.5, b + 0.5, 13, 13, 641) + 0.25 * noise(a + 0.5, b + 0.5, 6, 6, 642), 0, 0.99)) / 6
@pixel(units=32, out="height id side a b")
def vox(x, y):
    x, y = x + 0.5, y + 0.5
    i, j = floor(x), floor(y)
    t = top(i, j)
    a, b = x - i, y - j
    s = 0
    s = max(s, (top(i - 1, j) > t) * smoothstep(a, 0.35, 0.0))
    s = max(s, (top(i, j - 1) > t) * smoothstep(b, 0.35, 0.0))
    l = max((top(i - 1, j) < t) * smoothstep(a, 0.09, 0.05), (top(i, j - 1) < t) * smoothstep(b, 0.09, 0.05))
    return t, 1 + i % 32 + 32 * (j % 32), s, l, max(abs(a - 0.5), abs(b - 0.5))
s    = vox()
flowers = 0.3      # number of flower cubes
r, q = tile_random(s.id, seed=643).value, tile_random(s.id, seed=644).value
sp   = worley(scale=128, jitter=0, metric="chebyshev", seed=645)
pr   = tile_random(sp.id, seed=646).value
col  = mix("#4f9440", "#7dbb50", (0.6 * r + 0.6 * s.height).clamp()) * (0.86 + 0.26 * pr)
col  = mix(col, ramp(tile_random(s.id, seed=647).value, [(0, "#e86a78"), (0.4, "#f0d050"), (0.7, "#ecebe4")], interpolation="constant"), (0.08 * flowers - q).smoothstep(0, 0.001))
col  = mix(mix(col, "#7a5538", s.side * 0.75), "#c4e37c", s.a * 0.75)
material(relief=0.05, tile_size=16.0, base=surface(albedo=col, roughness=0.88 - 0.05 * pr, height=s.height + 0.012 * pr - 0.015 * s.b.smoothstep(0.46, 0.49)))
