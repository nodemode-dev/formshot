# Curly kale, 30 cm across: frilled and frizzed leaf edges folded a hundred times, deep green tops over shadowed blue-green hollows

frill = 0.6        # how tight the frills are
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=7, out="h fold tone")
def frizz(x, y):
    px = x + 0.35 * fbm(x, y, 1.6, 1.6, 2741, 3)
    py = y + 0.35 * fbm(x, y, 1.6, 1.6, 2742, 3)
    a = noise(px, py, 1.7, 1.7, 2743) + 0.35 * noise(px, py, 0.8, 0.8, 2744)
    b = noise(px, py, 1.3, 1.3, 2745) + 0.4 * noise(px, py, 0.6, 0.6, 2746)
    k = a * (3.5 + 3 * frill)
    g = abs(k - round(k)) * 2
    crest = 1 - g
    ruffle = 0.5 + 0.5 * sin(b * 24 + 3 * k)
    r1 = smoothstep(crest, 0.25, 0.95)
    return 0.2 + 0.6 * r1 * (0.72 + 0.4 * ruffle) + 0.12 * a, r1, ruffle
f    = frizz()
c2   = worley(scale=46, bend=0.5, seed=2747)
d    = fine_detail(size=0.02, specks=0.35, pits=0.2, seed=2748)
soft = fbm(freq=4, octaves=5, seed=2749)
leaf = mix(mix("#2f5a40", "#4a7f45", f.fold), "#93b85a", (f.fold * f.tone * (0.4 + 0.9 * soft)).smoothstep(0.35, 0.8)) * (0.45 + 0.55 * f.h.smoothstep(0.1, 0.8)) * (0.75 + 0.5 * d.tone)
leaf = mix(leaf, "#c3d59a", (0.08 - c2.border).smoothstep(0, 0.06) * 0.3)
material(relief=0.09 * (0.5 + depth), tile_size=0.3, base=surface(albedo=leaf, roughness=0.5 + 0.15 * d.tone, height=f.h + 0.03 * c2.border.smoothstep(0, 0.4) + 0.02 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
