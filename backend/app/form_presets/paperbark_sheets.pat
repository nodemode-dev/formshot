# Paperbark, melaleuca, 40 cm across: hundreds of paper-thin sheets torn across the trunk, cream, buff and rose, their edges loose and curling

torn = 0.6         # how ragged the sheets are
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
def sheet_of(size, amount, seed):
    return peel_off(density=aniso_noise(scale=(3, 12), octaves=4, seed=seed + 50), amount=amount, size=size, rough=0.4 + 0.5 * torn, curl=1, stretch=5, direction="x", seed=seed)
a, b, c = sheet_of(0.16, 0.5, 491), sheet_of(0.11, 0.45, 492), sheet_of(0.07, 0.35, 493)
fib  = warp(aniso_noise(scale=(7, 220), octaves=5, gain=0.72, seed=494), amount=0.02, freq=4, seed=495)
d    = fine_detail(size=0.02, specks=0.25, pits=0.1, cracks=0.2, seed=496)
one, two, three, four = mix("#cbb79c", "#e8dcc6", fib), mix("#b58f74", "#d9b89d", fib), mix("#c7a98a", "#e6cfb4", fib), mix("#97705a", "#c19a7e", fib)
col  = mix(mix(mix(one, two, a.gone), three, b.gone * 0.9), four, c.gone * a.gone)
edge = max(a.edge, max(b.edge, c.edge * a.gone))
h    = 0.9 - 0.25 * a.gone - 0.22 * b.gone - 0.15 * c.gone * a.gone + 0.12 * a.height + 0.12 * b.height + 0.08 * c.height
material(relief=0.024 * (0.5 + depth), tile_size=0.4, base=surface(albedo=mix(col, "#6d4c39", edge * 0.55) * (0.72 + 0.5 * d.tone), roughness=0.72 + 0.12 * fib, height=h + 0.08 * fib + 0.03 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
