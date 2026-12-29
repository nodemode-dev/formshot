# Ribbed entrance mat, 30 cm across: narrow black ribs broken by cross bars, grit lodged in the channels
grit = 0.4         # sand in the channels
@pixel(units=30, out="height low")
def ribs(x, y):
    a = abs(x - floor(x) - 0.5) * 2
    rib = smoothstep(a, 0.62, 0.4)
    k = floor(x)
    v = y / 5 + 0.5 * (k % 2)
    b = abs(v - floor(v) - 0.5) * 2
    cut = smoothstep(b, 0.9, 0.95)
    return rib * (1 - 0.8 * cut), 1 - rib * (1 - cut)
m    = ribs()
soft = fbm(freq=6, octaves=8, gain=0.68, seed=1)
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, seed=2)
g    = scatter(density=m.low.blur(0.003), count=int(4500 * grit), size=0.0035, scale=(0.3, 1), rough=0.8, seed=3)
r    = tile_random(g.id, seed=4).value
sand = g.height.smoothstep(0.15, 0.4) * m.low.smoothstep(0.3, 0.8)
col  = mix("#262729", "#3f4144", 0.6 * d.tone + 0.4 * soft)
col  = mix(col, "#7f7565", m.low * soft.smoothstep(0.4, 0.7) * grit * 0.7)
material(relief=0.016, tile_size=0.3, base=surface(albedo=mix(col, mix("#8d7a5f", "#c9b796", r), sand), roughness=0.66 + 0.16 * m.low, height=0.85 * m.height + 0.03 * d.height + 0.14 * g.height * m.low))
