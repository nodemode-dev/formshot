# Alhambra bone tile, 60 cm across: interlocking bone shapes standing and lying, white against black, green and honey glaze, nasrid dado
vary  = 0.3       # how much one piece differs from the next
chips = 0.3       # bare clay along the edges
shades = ["#ddd6c5", "#29292d", "#1d6a4e", "#c58d2e"]
@pixel(units=6, out="height id edge kind_color uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    e, bi, bj = -9, 0, 0
    for q, w in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
        px, py = x - i - q - 0.5, y - j - w - 0.5
        s = 1 - 2 * ((i + q + j + w + 20) % 2)
        d = min(0.5 + s * min(0.2, max(0, 0.5 - abs(px))) - abs(py), 0.5 - s * min(0.2, max(0, 0.5 - abs(py))) - abs(px))
        if d > e:
            e, bi, bj = d, i + q, j + w
    bi, bj = (bi + 6) % 6, (bj + 6) % 6
    k = (bi + bj) % 2 * (1 + (bi + 2 * bj) % 3)
    return smoothstep(e, 0.018, 0.075), 1 + bi + 6 * bj, e, shades[k], (((x - bi - 0.5 + 9) % 6) - 3, ((y - bj - 0.5 + 9) % 6) - 3)
t    = lay()
r, a, b = tile_random(t.id, seed=636).value, tile_random(t.id, seed=294).value, tile_random(t.id, seed=168).value
pool = fbm(freq=22, octaves=5, gain=0.56, seed=825)
d    = fine_detail(id=t.id, size=0.02, specks=0.3, pits=0.3, seed=451)
face = t.height.smoothstep(0.02, 0.2)
bare = (1.05 - t.height + 0.8 * fbm(freq=70, octaves=5, gain=0.7, seed=429) - 1.12 + chips).smoothstep(0, 0.06) * face * min(1, 20 * chips)
glaze = t.kind_color * (1 + vary * (1.5 * r - 0.75) + 0.6 * (pool - 0.5)) * (0.75 + 0.5 * d.tone)
clay  = mix("#a8694a", "#c99a78", d.tone)
grout = mix("#8f887a", "#b9b2a3", fbm(freq=96, octaves=4, gain=0.8, seed=255))
lean  = 0.12 * (t.uv.x * (a - 0.5) + t.uv.y * (b - 0.5))
material(relief=0.008, tile_size=0.6, base=surface(albedo=mix(grout, mix(glaze, clay, bare), face),
    roughness=mix(0.9, mix(0.07 + 0.16 * pool + 0.05 * r, 0.85, bare), face),
    height=0.6 * t.height + (4 * lean + 0.12 * r) * face + 0.05 * pool + 0.03 * d.height - 0.06 * bare))
