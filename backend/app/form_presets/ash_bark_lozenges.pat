# Old ash bark, 50 cm across: pale grey ridges that part and meet again in a net of upright diamonds round dark furrows

net  = 0.5         # how wide the ridges are
rain = 0.08        # wet after rain
algae = 0.3        # green film
@pixel(units=8, out="ridge side")
def lattice(x, y):
    px = x + 0.55 * fbm(x, y, 2.6, 2.6, 421, 3) + 0.07 * fbm(x, y, 0.4, 0.8, 422, 3)
    py = y + 1.1 * fbm(x, y, 2.6, 2.6, 423, 3)
    a, b = px + py * 0.5, px - py * 0.5
    da, db = abs(a - round(a)), abs(b - round(b))
    wide = 0.2 + 0.24 * net + 0.12 * noise(x, y, 1.2, 1.2, 424)
    r = max(1 - da / wide, 1 - db / wide)
    return max(r, 0), min(da, db)
l    = lattice()
fib  = aniso_noise(scale=(120, 14), octaves=5, gain=0.72, seed=425)
crk  = fractures(scale=16, width=0.003, wiggle=0.8, branches=0.6, detail=40, seed=426)
d    = fine_detail(size=0.02, specks=0.3, pits=0.3, cracks=0.4, seed=427)
r    = (l.ridge + 0.4 * (fib - 0.5)).clamp()
h    = r.smoothstep(0.0, 0.75) * (0.85 + 0.25 * fib) - 0.12 * crk.depth
bark = palette(colors=[(0, "#8e877a"), (0.5, "#a39c8d"), (0.85, "#776f62"), (1, "#8b8a74")], size=0.12, seed=428) * (0.35 + 0.35 * h + 0.65 * d.tone)
bark = mix(bark, "#6f7d4d", fbm(freq=4, octaves=6, gain=0.65, seed=429).smoothstep(0.6 - 0.2 * algae, 0.75) * algae)
material(relief=0.045, tile_size=0.5, base=surface(albedo=mix("#3a332a", bark, h.smoothstep(0.02, 0.3)), roughness=0.9, height=h + 0.07 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
