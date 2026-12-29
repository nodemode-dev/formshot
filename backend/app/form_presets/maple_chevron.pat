# Maple chevron floor, 1.4 m across: pale blocks cut at a slant that meet in long straight seams, pencil lines and little flame
flame = 0.4        # strength of the curl across the grain
@pixel(units=8, out="height id uv")
def chevron(x, y):
    c = floor(x)
    u = x - c
    k = c % 2
    s = u
    if k > 0.5:
        s = 1 - u
    v = (y + s * 0.75) * 2
    j = floor(v)
    f = v - j
    e = min(min(u, 1 - u) * 1.0, min(f, 1 - f) * 0.4)
    return smoothstep(e, 0.004, 0.018), 1 + c + 8 * ((j + 16) % 16), (s, f)
b    = chevron()
w    = wood_grain(uv=b.uv, id=b.id, ring_scale=7, ring_warp=0.4, ring_strength=0.4, fiber_scale=280, fiber_strength=0.35, knots=0.03, checks=0, direction="x", seed=2)
r    = tile_random(b.id, seed=3).value
curl = 0.5 + 0.5 * sin((b.uv.x * 9 + 2 * fbm(freq=6, octaves=4, seed=4) + 5 * r) * 6.2832)
wood = ramp(w.grain, [(0, "#b58d5f"), (0.45, "#d1ae80"), (1, "#e4caa2")]) * (0.88 + 0.2 * r) * (1 - 0.13 * flame * curl)
material(relief=0.001, tile_size=1.4, base=surface(albedo=mix("#4d3722", wood, b.height), roughness=0.34 - 0.1 * flame * curl + 0.3 * (1 - b.height), height=0.8 * b.height + 0.1 * r + 0.08 * w.height))
