# Ponderosa pine bark, 1 m across: broad orange plates built of jigsaw-shaped flakes, parted by black furrows, the tree that smells of vanilla

orange = 0.6       # how bright the plates are
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=5, out="d who")
def plates(x, y):
    px = x + 0.16 * fbm(x, y, 0.9, 0.9, 471, 4)
    py = y + 0.16 * fbm(x, y, 0.9, 0.9, 472, 4)
    near, far, who = 9, 9, 0
    v = py / 1.6667
    for m in range(4):
        for n in range(4):
            i, j = floor(px) + m - 1, floor(v) + n - 1
            a, b = (i + 25) % 5, (j + 15) % 3
            r = hypot(px - i - 0.15 - 0.7 * rnd(a, b, 473), (v - j - 0.15 - 0.7 * rnd(a, b, 474)) * 1.25)
            if r < near:
                far, near, who = near, r, 1 + a + 5 * b
            elif r < far:
                far = r
    return far - near, who
p    = plates()
j1   = colonies(size=0.06, levels=2, amount=1, lobes=1, edge=0.15, texture="smooth", rim_width=0.004, stretch=1, seed=475)
j2   = colonies(size=0.045, levels=2, amount=0.9, lobes=1, edge=0.15, texture="smooth", rim_width=0.003, seed=476)
r, s = tile_random(j1.id, seed=477).value, tile_random(j2.id, seed=478).value
q    = tile_random(p.who, seed=479).value
d    = fine_detail(size=0.02, specks=0.3, pits=0.25, cracks=0.2, seed=480)
gap  = p.d.smoothstep(0.03, 0.17)
base_c = mix(mix("#8f6a50", "#b0703f", orange), mix("#b28d70", "#d59657", orange), 0.5 * q + 0.5 * d.tint)
col  = mix(base_c, mix("#a65f37", "#dba56d", r), j1.mask * 0.7)
col  = mix(col, mix("#8a5134", "#c98a58", s), j2.mask * 0.6) * (0.5 + 0.8 * d.tone)
rim  = max(j1.rim * j1.mask, j2.rim * j2.mask)
h    = gap * (0.68 + 0.14 * q) + gap * (0.1 * j1.mask + 0.09 * j2.mask) - 0.07 * rim
material(relief=0.05 * (0.5 + depth), tile_size=1.0, base=surface(albedo=mix("#262019", mix(col, "#5f3820", rim * 0.6), gap.smoothstep(0.1, 0.7)), roughness=0.86, height=h + 0.04 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
