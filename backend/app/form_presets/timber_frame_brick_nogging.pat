# Timber frame with brick nogging, 1.8 m across: dark oak posts, rails and braces with panels of bricks laid herringbone and level between them
grime = 0.4        # weather
grey = 0.35        # silvering of the oak
@pixel(units=32, out="id wood_id uv")
def lay(x, y):
    px, py = x % 16, y % 16
    ci, cj = floor(x / 16), floor(y / 16)
    if min(px, 16 - px) < 1.15:
        return 0, 1 + floor((x + 8) / 16) % 2 + 4 * 0, (y / 32, 0.5 + ((px + 8) % 16 - 8) / 8)
    if min(py, 16 - py) < 1.05:
        return 0, 10 + ci + 2 * (floor((y + 8) / 16) % 2), (x / 32, 0.5 + ((py + 8) % 16 - 8) / 8)
    s = 1 - 2 * ((ci + cj) % 2)
    q = (py - 1) * 0.55 - (8 + s * (px - 8)) + 2.0
    if abs(q) < 1.05:
        return 0, 20 + ci + 2 * cj, (y / 28, 0.5 + q / 8)
    if (ci + cj) % 2 == 0:
        u, v = (x + y) * 0.7071 / 1.05, (y - x) * 0.7071 / 1.05
        i, j = floor(u), floor(v)
        k = (i - j) % 6
        if k < 3:
            return 1 + (i - k + 80) + 170 * (j + 60), 0, (0, 0)
        kk = (j - i + 5) % 6
        return 40000 + (i + 80) + 170 * (j - (5 - k) + 60), 0, (0, 0)
    jj = floor(y / 1.3333)
    return 90000 + 40 * jj + floor((x + 2 * (jj % 2)) / 4), 0, (0, 0)
w    = lay()
b    = bricks(id=w.id, size=0.0417, joint=0.005, variety=0.6, chips=0.5, pits=0.2, recess=0.3, hollow=0.35, smear=0.08, aged=0.25, worn=0.3, seed=601)
own  = tile_random(b.piece, seed=602)
clay = ramp(own, [(0, "#905442"), (0.333, "#a26652"), (0.667, "#804737"), (1, "#b27f67")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#c4b8a2" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
soot = fbm(freq=3, octaves=9, gain=0.63, seed=606).levels(0.42, 0.78) * grime
wall = wall * mix("#ffffff", "#a8a098", soot)
oak  = wood_grain(uv=w.uv, id=w.wood_id, ring_scale=9, fiber_scale=60, splinters=0.6, checks=0.7, seed=607)
beam = (w.wood_id == 0).smoothstep(0.6, 0.4)
tim  = mix(ramp(oak.grain, [(0, "#3a2c22"), (0.5, "#584333"), (1, "#7a614b")]), "#8b857a" * (0.6 + 0.6 * oak.grain), grey) * (1 - 0.6 * oak.checks)
wall = mix(wall, tim, beam)
material(relief=0.0417, tile_size=1.8, base=surface(albedo=wall, roughness=mix(0.9, 0.78, beam), height=mix(b.height, 0.75 + 0.3 * oak.height - 0.3 * oak.checks, beam)))
