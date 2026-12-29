# Solar sail, 2 m across: crinkled silver film in triangular bays held by thin carbon ribs, gold tape at the seams, tiny tears mended with patches
crumple = 0.5      # how crumpled the film is
@pixel(units=4, out="rib tape id")
def bays(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i, y - j
    d1 = min(min(a, 1 - a), min(b, 1 - b))
    s = a - b
    if (i + j) % 2 == 1:
        s = a + b - 1
    d = min(d1, abs(s) * 0.7071)
    f = (a + b + i) * 6
    st = smoothstep(abs(f - floor(f) - 0.5), 0.12, 0.06)
    return smoothstep(d, 0.022, 0.012), smoothstep(d, 0.06, 0.055), 1 + (s > 0) + 2 * (i % 4) + 8 * (j % 4)
b    = bays()
fo   = folded(count=(8, 8), fold=0.25, rumple=0.6 * crumple, crumple=0.3 + 0.7 * crumple, stiff=0.7, seed=1421)
w1   = worley(scale=14, metric="manhattan", bend=0.1, seed=1422)
q    = tile_random(w1.id, seed=1424).value
fine = fbm(freq=60, octaves=4, gain=0.8, seed=1425)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=1426)
pt   = scatter(count=9, shape="square", size=0.02, scale=(0.6, 1), profile="flat", outline="clean", evenness=0.5, seed=1427).height.threshold(0.2)
tp   = max(b.tape * (1 - b.rib), pt).threshold(0.5)
rb   = b.rib.threshold(0.5)
foil = mix("#c3c8cc", "#e6e8e6", 0.5 * soft + 0.4 * q)
gold = mix("#d8a94c", "#eccb80", fine)
material(relief=0.014, tile_size=2.0, base=surface(albedo=mix(mix(foil, gold, tp), mix("#2f3134", "#4a4c50", fine), rb), roughness=mix(mix(0.1 + 0.14 * soft, 0.3 + 0.1 * fine, tp), 0.5, rb), height=0.55 * fo.height + 0.06 * q + 0.1 * tp + 0.4 * b.rib, metallic=1 - rb))
