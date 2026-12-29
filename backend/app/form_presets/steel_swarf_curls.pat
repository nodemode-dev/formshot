# Lathe turnings, 15 cm across: long curls of steel swarf in a tangle, tight helixes with saw edges, straw and blue from the cut
blue = 0.5         # heat colour on the chips
a    = scatter(count=70, shape="line", size=0.19, scale=(0.5, 1), aspect=0.2, value=(0.35, 1), profile="flat", softness=0, outline="clean", rough=0, seed=207)
b    = scatter(count=80, shape="line", size=0.16, scale=(0.5, 1), aspect=0.18, value=(0.0, 0.6), profile="flat", softness=0, outline="clean", rough=0, seed=214)
@pixel(units=1, out="height id tone")
def form(x, y, h1, u1, v1, r1, h2, u2, v2, r2):
    best, me, tn = 0, 0, 0
    for k in range(2):
        h, u, v, r = (h1, u1, v1, r1) if k == 0 else (h2, u2, v2, r2)
        if h > 0.02:
            v = clamp(v, -1, 1)
            s = asin(v) / 6.2832
            n = 9 + floor(8 * r)
            for q in range(2):
                t = u * n + (s if q == 0 else 0.5 - s)
                f = fract(t)
                if f < 0.62:
                    c = sqrt(max(1 - v * v, 0))
                    z = 0.55 * h + (0.24 * c if q == 0 else -0.2 * c) + 0.12 * f
                    if z > best:
                        best, me, tn = z, 1 + k, r * 0.6 + 0.4 * f
    return max(best, 0), me, tn
m    = form(h1=a.height, u1=a.uv.x, v1=a.uv.y, r1=tile_random(a.id, seed=221).value, h2=b.height, u2=b.uv.x, v2=b.uv.y, r2=tile_random(b.id, seed=228).value)
on   = m.height.threshold(0.06)
fine = fbm(freq=100, octaves=3, gain=0.9, seed=235)
tint = ramp(m.tone, [(0, "#d3d5d6"), (0.35, "#e0cfa0"), (0.5, "#c69a80"), (0.62, "#a184ac"), (0.78, "#8296c8"), (1, "#c9ced2")])
floor_ = fbm(freq=50, octaves=5, gain=0.8, seed=242)
material(relief=0.16, tile_size=0.15, base=surface(albedo=mix(mix("#26272a", "#45474a", floor_), mix(mix("#a9acae", "#e0e2e3", fine), tint, blue + 0.3), on), metallic=on, roughness=mix(0.6, 0.16 + 0.16 * fine, on), height=m.height + 0.03 * floor_ * (1 - on)))
