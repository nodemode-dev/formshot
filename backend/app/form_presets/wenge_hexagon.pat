# Wenge, 1.2 m across: hexagon floor blocks glued from three rhombs with the grain turning, almost black with fine brown lines, waxed and polished by hand
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.3        # worn and faded patches
@pixel(units=1, out="height id uv way")
def lay(x, y):
    best, id, ax, ay = 9, 0, 0, 0
    u, v = x * 5, y * 6
    for k in range(3):
        j = floor(v) - 1 + k
        o = 0.5 * (j % 2)
        i = floor(u - o)
        dx, dy = u - o - i - 0.5, (v - j - 0.5) * 0.866
        d = max(abs(dx), abs(dx) * 0.5 + abs(dy) * 0.866)
        if d < best:
            best, id, ax, ay = d, 1 + i % 5 + 5 * (j % 6), dx, dy
    e = (0.5 - best) / 5
    k, p, q = 0, ay, ax
    if ax >= 0 and ay * 1.732 < ax * 1 + 0.0 or ax < 0 and ay * 1.732 < 0 - ax:
        k = 0
        p, q = ax, ay
    s0, s1, s2 = ax * 0.866 - ay * 0.5, ay, 0 - ax * 0.866 - ay * 0.5
    m = min(s0, min(s1, s2))
    if m == s0:
        k, p, q = 1, ax * 0.5 + ay * 0.866, s0
    elif m == s2:
        k, p, q = 2, ax * 0.5 - ay * 0.866, s2
    else:
        k, p, q = 0, ax, s1
    n1 = max(min(s0, s1), max(min(s1, s2), min(s0, s2)))
    e = min(e, (n1 - m) / 10)
    return smoothstep(e, 0.001, 0.004), id + 100 * k, (p + 0.5, q + 0.5), k
t    = lay()
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=5, ring_warp=0.35, fiber_scale=240, fiber_strength=0.8, knots=0, checks=0.03, seed=2)
r, q = tile_random(t.id, seed=3).value, tile_random(t.id, seed=4).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=5).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#2a1e19"), (0.33, "#3a2a22"), (0.67, "#4c392f"), (1.0, "#5f493c")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#2a1e19", w.knots * 0.7), "#5f493c", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
body = body * (0.75 + 0.55 * t.way)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0018, tile_size=1.2, base=surface(albedo=mix("#32261c", body, face), roughness=mix(0.9, 0.32 + 0.15 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
