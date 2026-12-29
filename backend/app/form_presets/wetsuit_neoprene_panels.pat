# Wetsuit neoprene, 40 cm across: smooth black skin and blue jersey panels joined by flatlock seams, fine knit, salt marks
salt = 0.3         # dried salt
depth = 0.5        # depth of the relief
@pixel(units=4, out="d side which stitch")
def panel(x, y):
    c = 1.0 + 0.45 * sin(1.5708 * y) + 0.1 * sin(3.1416 * y + 1)
    c2 = 3.0 + 0.3 * sin(1.5708 * y + 2.2)
    c3 = 2.0 + 0.35 * sin(1.5708 * x + 0.6)
    d1, d2 = x - c, x - c2
    d1 -= 4 * round(d1 / 4)
    d2 -= 4 * round(d2 / 4)
    inn = (d1 > 0) * (d2 < 0) + 0 if d1 > 0 and d2 < 0 else 0
    d3 = y - c3
    d3 -= 4 * round(d3 / 4)
    s = min(abs(d1), abs(d2))
    al = y
    w = 1 if inn > 0.5 else 2
    if inn < 0.5:
        if abs(d3) < s:
            al = x
        s = min(s, abs(d3))
        w = 3 if d3 > 0 else 2
    m = al * 22
    f = m - floor(m)
    z = abs(2 * f - 1) * 0.1 - 0.05
    sg = d1 if abs(d1) < abs(d2) else d2
    st = smoothstep(abs((s if sg > 0 else -s) - z), 0.02, 0.008) * (s < 0.07)
    return s, 0, w, st
p    = panel()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=208)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=218)
kn   = waves(shape="sine", freq=(64, 0)) * waves(shape="sine", freq=(0, 64))
kind = (p.which - 1.5).smoothstep(0, 0.01)
k3   = (p.which - 2.5).smoothstep(0, 0.01)
jers = mix("#1f5f8f", "#3b86b6", 0.5 * kn + 0.3 * soft + 0.2 * fine)
skin = mix("#242629", "#3c4043", 0.5 * soft + 0.5 * fine)
grey = mix("#43484d", "#656b70", 0.5 * kn + 0.5 * fine)
col  = mix(mix(jers, skin, kind), grey, k3)
bloom = (0.7 * soft + 0.4 * fine - 0.72 + 0.3 * salt).smoothstep(0, 0.2)
material(relief=0.008, tile_size=0.4, base=surface(albedo=mix(mix(col, "#b9c0c2", bloom * 0.45), "#e2703a", p.stitch),
    roughness=mix(mix(0.85, 0.34, kind), 0.8, k3) + 0.15 * bloom, height=(0.5 + 0.35 * p.d.smoothstep(0.0, 0.3) + 0.07 * kn * (1 - kind * (1 - k3)) + 0.1 * p.stitch + 0.05 * soft) * (0.4 + 1.2 * depth)))
