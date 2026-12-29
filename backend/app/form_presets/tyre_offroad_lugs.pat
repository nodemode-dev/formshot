# Off-road tyre tread, 40 cm across: big staggered rubber blocks with stepped sides and slits, clay packed in the gaps, small stones
clay = 0.5         # clay between the lugs
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=4, out="height id sipe")
def lugs(x, y):
    best, me, sp = 0, 0, 0
    for k in range(2):
        for m in range(3):
            j = floor(y - 0.5 * k) + m - 1
            cx, cy = 1 + 2 * k, j + 0.5 + 0.5 * k
            for q in range(2):
                sg = 1 - 2 * q
                dx = x - cx
                dx -= 4 * round(dx / 4)
                a, b = dx * sg - 0.48, y - cy - 0.25 * sg
                b2 = b + 0.32 * a
                d = box(a, b2, 0.44 - 0.12 * b2, 0.29 + 0.1 * a, 0.05)
                n = box(a - 0.42, b2 + 0.16, 0.12, 0.09, 0.02)
                e = min(-d, n)
                if e > 0:
                    h = 0.3 + 0.35 * smoothstep(e, 0, 0.05) + 0.35 * smoothstep(e, 0.05, 0.08)
                    if h > best:
                        w = abs(b2 + 0.03 * (abs(2 * fract(a * 5) - 1) - 0.5) * 2)
                        best, me, sp = h, 1 + q + 2 * k + 4 * (j % 4), smoothstep(w, 0.018, 0.01) * smoothstep(abs(a), 0.32, 0.26)
    return best, me, sp
p    = lugs()
r    = tile_random(p.id, seed=237).value
soft = fbm(freq=6, octaves=6, gain=0.62, seed=246)
d    = fine_detail(size=0.02, specks=0.3, pits=0.25, seed=254)
st   = scatter(density=1 - p.height.smoothstep(0.1, 0.4), count=150, shape="pebble", size=0.011, scale=(0.4, 1), seed=265)
low  = p.height.smoothstep(0.5, 0.05)
mudd = (low * 0.8 + 0.5 * soft + 0.3 * d.tone - 1.05 + 0.6 * clay).smoothstep(0, 0.2)
earth = mix("#7a5a3c", "#a98a62", 0.5 * soft + 0.5 * d.tone)
material(relief=0.05, tile_size=0.4, base=surface(albedo=(mix(mix(mix("#262627", "#454546", 0.6 * d.tone + 0.3 * soft + 0.1 * r), earth, mudd), "#b3a48f", st.height.smoothstep(0.2, 0.4) * low)) * (1 - 0.4 * vary * tile_random(p.id, seed=272).value),
    roughness=0.78 + 0.12 * mudd, height=(0.9 * p.height - 0.35 * p.sipe * p.height + 0.16 * mudd * (0.6 + 0.6 * soft) + 0.02 * d.height + 0.12 * st.height * low) * (0.4 + 1.2 * depth)))
