# Spalled concrete, 80 cm across: skin burst off a rusty bar grid, ribbed steel showing, orange bleeding into the grey
spall = 0.5        # how much skin has burst off
@pixel(units=4, out="bar rib_")
def bars(x, y):
    best, rb = 0, 0
    for k in range(2):
        c, o = x, y
        if k == 1:
            c, o = y, x
        d = c - floor(c) - 0.5 + 0.02 * noise(x, y, 2, 2, 3 + k)
        if abs(d) < 0.085:
            z = sqrt(1 - (d / 0.085) ** 2)
            f = o * 15 + d * 6
            r = smoothstep(abs(f - floor(f) - 0.5), 0.22, 0.12)
            h = z * (0.85 - 0.15 * k) + 0.12 * r * z
            if h > best:
                best, rb = h, r
    return best, rb
b    = bars()
near = b.bar.blur(0.03).auto_levels()
tear = fbm(freq=5, octaves=9, gain=0.66, seed=1)
gone = (tear + 0.35 * near - 0.98 + 0.55 * spall).smoothstep(0, 0.012)
g    = aggregate(size=0.022, smallest=0.005, amount=0.8, seed=2)
c    = cast_concrete(holes=0.4, ties=[(0.5, 0.5)], repeat=(1, 1), tie_size=0.0101, joints=0, seed=3)
d    = fine_detail(size=0.02, specks=0.4, pits=0.4, seed=4)
steel = b.bar.smoothstep(0.02, 0.1)
skin = mix("#97948d", "#b7b4ac", c.tone) * (0.5 + c.tone)
skin = mix(skin, "#a5673c", near * tear.smoothstep(0.45, 0.65) * 0.55)
inner = mix("#857f75", "#b3ab9e", g.height) * (0.5 + d.tone)
rust = mix("#54290f", "#a85a2a", d.tone)
deep = mix(0.3 + 0.22 * g.height, max(0.3 + 0.2 * g.height, 0.42 + 0.34 * b.bar), steel)
material(relief=0.045, tile_size=0.8, base=surface(albedo=mix(skin, mix(mix(inner, "#9a5f38", near * 0.4), rust, steel), gone), roughness=0.9, height=mix(0.86 + 0.1 * c.height, deep, gone) + 0.03 * d.height))
