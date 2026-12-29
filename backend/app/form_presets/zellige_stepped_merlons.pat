# Zellige with stepped battlements, 80 cm across: stair-edged diamonds nested in rings of white, black, blue and honey, crenellated wall border pattern
vary  = 0.3       # how much one piece differs from the next
chips = 0.3       # bare clay along the edges
shades = ["#c38f33", "#ded6c4", "#26262b", "#1c4684", "#ded6c4", "#1f7f7c"]
@pixel(units=48, out="height id edge kind_color uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    own, k, bx, by, e = 0, 0, 0, 0, 9
    for m, (q, w) in enumerate(((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1))):
        a, b = i + q + 0.5, j + w + 0.5
        cx, cy = 12 * floor(a / 12) + 6, 24 * floor(b / 24) + 12
        s = 0
        if abs(a - cx) * 2 + abs(b - cy) > 12.1:
            s = 1
            cx, cy = 12 * floor((a + 6) / 12), 24 * floor((b + 12) / 24)
        ring = floor((abs(a - cx) * 2 + abs(b - cy)) / 4.05)
        way = (a > cx) + 2 * (b > cy)
        if ring < 0.5:
            way = 0
        who = 1 + (cx + 48) % 48 + 48 * ((cy + 48) % 48) + 4096 * (ring + 4 * way)
        if m == 0:
            own, k, bx, by = who, ring + 3 * s, cx + (ring > 0) * ring * 1.6 * sign(a - cx), cy + (ring > 0) * 3 * ring * sign(b - cy)
        elif who != own:
            e = min(e, (q == 1) * (i + 1 - x) + (q == -1) * (x - i) + (w == 1) * (j + 1 - y) + (w == -1) * (y - j))
    e = e * 0.25
    return smoothstep(e, 0.03, 0.13), own, e, shades[k], (0.2 * (x - bx), 0.2 * (y - by))
t    = lay()
r, a, b = tile_random(t.id, seed=734).value, tile_random(t.id, seed=788).value, tile_random(t.id, seed=602).value
pool = fbm(freq=22, octaves=5, gain=0.56, seed=135)
d    = fine_detail(id=t.id, size=0.02, specks=0.3, pits=0.3, seed=469)
face = t.height.smoothstep(0.02, 0.2)
bare = (1.05 - t.height + 0.8 * fbm(freq=70, octaves=5, gain=0.7, seed=267) - 1.12 + chips).smoothstep(0, 0.06) * face * min(1, 20 * chips)
glaze = t.kind_color * (1 + vary * (1.5 * r - 0.75) + 0.6 * (pool - 0.5)) * (0.75 + 0.5 * d.tone)
clay  = mix("#a8694a", "#c99a78", d.tone)
grout = mix("#8f887a", "#b9b2a3", fbm(freq=96, octaves=4, gain=0.8, seed=417))
lean  = 0.1 * (t.uv.x * (a - 0.5) + t.uv.y * (b - 0.5))
material(relief=0.008, tile_size=0.8, base=surface(albedo=mix(grout, mix(glaze, clay, bare), face),
    roughness=mix(0.9, mix(0.07 + 0.16 * pool + 0.05 * r, 0.85, bare), face),
    height=0.6 * t.height + (4 * lean + 0.12 * r) * face + 0.05 * pool + 0.03 * d.height - 0.06 * bare))
