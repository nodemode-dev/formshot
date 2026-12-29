# Ink wash mountains, 50 cm across: ridge behind ridge in thinned black ink, dark crests melting into mist, brush-dotted trees on the nearest slopes
mist = 0.5         # how pale the valleys are
@pixel(units=6, out="tone id dotz")
def ridge(x, y):
    tone, me, tr = 0, 0, 0
    for k in range(6):
        j = floor(y) + k - 3
        jj = j % 6
        c = 1.9 * fbm(x, jj * 1.0 + 0.5, 2.0, 1, 1721 + jj, 6, 0.55)
        d = y - j - c
        if d > 0:
            dk = 0.35 + 0.65 * rnd(jj, 1, 1722)
            tone = dk * exp(-d * (0.7 + 1.6 * mist)) * 1.25 + 0.12 * dk * smoothstep(d, 0.03, 0.0)
            me = 1 + jj
            tr = 0
            u = floor(x * 9)
            for w in range(3):
                uu = u + w - 1
                a = rnd(uu % 54, jj, 1723)
                if a > 0.55 and dk > 0.6:
                    q = hypot((x * 9 - uu - 0.5), (d - 0.02 - 0.05 * a) * 6)
                    tr = max(tr, smoothstep(q + 0.35 * noise(x, y, 0.05, 0.05, 1724), 0.6, 0.35))
            d2 = x * 1.0
    return tone, me, tr
s    = ridge()
tooth = fbm(freq=70, octaves=4, gain=0.72, seed=1725)
fibre = scratches(count=900, length=(0.02, 0.08), width=0.0008, angle_spread=360, curve=0.8, seed=1726)
bleed = warp(fbm(freq=5, octaves=6, gain=0.58, seed=1727), amount=0.06, freq=5, octaves=3, seed=1728)
v    = (s.tone * (0.75 + 0.55 * bleed) + 0.75 * s.dotz * (0.6 + 0.5 * bleed)).clamp()
v    = v * (0.9 + 0.35 * (0.5 - tooth))
paper = mix("#e2dac6", "#efeadc", 0.7 * tooth + 0.3 * fibre)
material(relief=0.0018, tile_size=0.5, base=surface(albedo=mix(paper, "#26282c", v.clamp(0, 0.95)), roughness=0.86 + 0.06 * tooth, height=0.6 * tooth + 0.2 * fibre))
