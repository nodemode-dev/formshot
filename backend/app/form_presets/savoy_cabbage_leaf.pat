# Savoy cabbage leaf, 25 cm across: one crinkled leaf, blistered between a branching net of white ribs, blue-green on the bubbles and yellow in the folds

blister = 0.6      # how puffed up it is
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=6, out="rib")
def ribs(x, y):
    a = abs(x - 3 + 0.12 * noise(x, y, 2, 2, 2701))
    best = smoothstep(a, 0.17, 0.06)
    s = y + 0.75 * a - 0.05 * a * a + 0.12 * noise(x, y, 1.2, 1.2, 2702) + (0.4 * (1 - a / 3) if x > 3 else 0)
    k = s / 1.5
    g = abs(k - round(k)) * 1.5
    best = max(best, 0.9 * smoothstep(g, 0.11 * (1.25 - a / 3.4), 0.03))
    m = (a * 1.1 - 0.7 * (k - round(k)) * (1 if k > round(k) else -1) * 1.5 + 0.1 * noise(x, y, 0.6, 0.6, 2703)) / 0.62
    return max(best, 0.6 * smoothstep(abs(m - round(m)), 0.1, 0.02) * smoothstep(a, 0.2, 0.5))
v    = ribs()
c1   = worley(scale=17, bend=0.45, seed=2704)
c2   = worley(scale=40, bend=0.45, seed=2705)
puff = c1.border.smoothstep(0, 0.45).pow(0.6)
fine = c2.border.smoothstep(0, 0.4)
net  = max((0.09 - c1.border).smoothstep(0, 0.07) * 0.75, (0.08 - c2.border).smoothstep(0, 0.06) * 0.35)
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=2706)
soft = fbm(freq=3, octaves=5, seed=2707)
leaf = mix(mix("#a9b95a", "#6f9a52", puff), "#4f8066", (puff * (0.35 + 0.8 * soft)).smoothstep(0.3, 0.8) * 0.75) * (0.78 + 0.4 * d.tone)
line = max(v.rib, net)
h    = 0.25 + 0.42 * puff * (0.4 + blister) * (1 - 0.7 * v.rib) + 0.08 * fine + 0.24 * v.rib - 0.06 * net
material(relief=0.045 * (0.5 + depth), tile_size=0.25, base=surface(albedo=mix(leaf, "#dfe4bd", line * 0.8), roughness=0.44 + 0.15 * d.tone, height=h + 0.02 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
