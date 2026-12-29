# Board and batten siding, 2.4 m across: wide upright boards with a narrow strip nailed over every joint, tarred black barn wood, silver grain wearing through
worn = 0.4         # stain worn off the grain
grime = 0.3        # pale dust
@pixel(units=12, out="h1 id uv nail")
def lay(x, y):
    i = floor(x / 1.7142857)
    a = x - 1.7142857 * i - 0.8571429
    c = 0.8571429 - abs(a)
    s = floor((x + 0.8571429) / 1.7142857) % 7
    n = 0
    if c < 0.17:
        b = x - 1.7142857 * round(x / 1.7142857)
        yy = (y + 3 * rnd(s, 2, 3)) % 3
        n = smoothstep(hypot(b, yy - 1.5), 0.055, 0.035)
        return 1.25 + 0.20 * smoothstep(0.17 - abs(b), 0, 0.03), 20 + s, (y / 12, 0.5 + b / 6), n
    yy = (y + 3 * rnd(i, 4, 3)) % 3
    n = smoothstep(hypot(abs(a) - 0.45, yy - 1.5), 0.055, 0.035)
    return 0.32 + 0.10 * rnd(i, 1, 3) + 0.05 * (a / 0.86) ** 2, 1 + i, (y / 12, 0.5 + a / 6), n
w    = lay()
g    = wood_grain(uv=w.uv, id=w.id, ring_scale=6, fiber_scale=46, splinters=0.7, knots=0.5, checks=0.6, seed=1701)
own  = tile_random(w.id, seed=1702).value
soft = fbm(freq=4, octaves=9, gain=0.67, seed=1703)
bare = (g.grain + 0.6 * (soft - 0.5) + 0.3 * (own - 0.5) - 1.1 + 0.8 * worn).smoothstep(0, 0.2)
wall = mix(mix("#33312f", "#57524c", 0.6 * g.grain + 0.5 * own), "#9c958a" * (0.6 + 0.7 * g.grain), bare)
wall = mix(wall, "#2a2623", 0.7 * g.checks)
wall = mix(wall, "#a59c8c", 0.4 * grime * soft.smoothstep(0.45, 0.75))
wall = mix(wall, "#74503a", 0.8 * w.nail)
material(relief=0.018, tile_size=2.4, base=surface(albedo=wall, roughness=0.72 + 0.2 * bare, height=w.h1 + 0.14 * g.height - 0.15 * g.checks + 0.05 * w.nail))
