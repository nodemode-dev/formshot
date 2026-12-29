# Mad weave basket, 24 cm across: three directions of broad strips plaited shut so that stars and cubes appear, malay anyam gila in tan, brown and black palm
gloss = 0.4        # shine of the leaf
@pixel(units=7, out="height id way skin")
def mad(x, y):
    v = y * 8 / 7
    f = (v, x - v / 2 + 0.5, x + v / 2)
    best, me, w, sk = 0, 0, 0, 0
    for n in range(3):
        t = f[n]
        i = floor(t + 0.5)
        a = (t - i) / 0.485
        s, o = f[(n + 1) % 3], f[(n + 2) % 3]
        if abs(a) < 1:
            near1, near2 = abs(s - floor(s + 0.5)), abs(o - floor(o + 0.5))
            z = 0.45 + 0.36 * smoothstep(near1, 0.5, 0.2) - 0.3 * smoothstep(near2, 0.5, 0.2) + 0.1 * sqrt(1 - a * a)
            if z > best:
                best, me, w, sk = z, 1 + n * 30 + (0 if n > 0 else i % 8), n, a
    return best, me, w, sk
k    = mad()
r    = tile_random(k.id, seed=851).value
d    = fine_detail(id=k.id, size=0.03, specks=0.3, pits=0.1, seed=852)
base_ = mix(mix("#d3b27a", "#8a5a36", k.way == 1), "#3f322b", k.way == 2)
leaf = base_ * (0.75 + 0.4 * r) * (0.5 + 0.9 * d.tone) * (0.35 + 0.65 * k.height.smoothstep(0.25, 0.8)) * (1 - 0.35 * k.skin.abs().pow(6))
material(relief=0.012, tile_size=0.24, base=surface(albedo=mix(leaf, "#241c15", k.id == 0), roughness=0.65 - 0.3 * gloss + 0.15 * d.tone, height=k.height + 0.02 * d.height))
