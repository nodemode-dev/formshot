# Drip painting, 1.2 m across: looping threads and spots of enamel flung over raw canvas in black, white, silver grey and brick, layer on layer
dense = 0.6        # how many threads
def skein(n, w, seed):
    return scratches(count=int(6 + n * dense), length=(0.25, 0.5), width=w, width_var=0.7, angle_spread=360, curve=1.0, profile="round", depth=(0.6, 1), rough=0.8, seed=seed)
def drops(n, z, seed):
    return scatter(count=int(10 + n * dense), size=z, scale=(0.08, 1), softness=0.6, rough=0.5, seed=seed).height
a = max(skein(150, 0.012, 1731), drops(500, 0.012, 1732)).smoothstep(0.12, 0.3)
b = max(skein(120, 0.016, 1733), drops(300, 0.018, 1734)).smoothstep(0.12, 0.3)
c = max(skein(100, 0.011, 1735), drops(400, 0.01, 1736)).smoothstep(0.12, 0.3)
e = max(skein(120, 0.008, 1737), drops(700, 0.007, 1738)).smoothstep(0.12, 0.3)
f = max(skein(70, 0.024, 1739), drops(120, 0.026, 1740)).smoothstep(0.12, 0.3)
wv   = weave(count=140, seed=1741)
fine = fbm(freq=60, octaves=4, seed=1742)
col  = mix("#b8a482", "#d2c09c", wv.height)
col  = mix(col, mix("#8f9294", "#a8aaaa", fine), f)
col  = mix(col, "#a03c28", c)
col  = mix(col, mix("#e2ddd0", "#efebe0", fine), b)
col  = mix(col, "#232326", a)
col  = mix(col, "#d8a83c", e * 0.0 + (e - a * 0.3).clamp() * 0.95)
on   = max(max(a, b), max(c, max(e, f)))
material(relief=0.008, tile_size=1.2, base=surface(albedo=col, roughness=mix(0.88, 0.26 + 0.2 * fine, on), height=0.15 * wv.height + 0.2 * f + 0.2 * c + 0.25 * b + 0.3 * a + 0.2 * e))
