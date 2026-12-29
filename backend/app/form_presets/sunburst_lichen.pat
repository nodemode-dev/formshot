# Sunburst lichen, 10 cm across: orange-yellow leafy rosettes crowded with little orange plates, spreading in rings over a pale stone
plates = 0.6       # fruiting plates
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h far edge2")
def sunburst(x, y):
    best, fa, ed = 0, 0, 0
    for lay in range(2):
        for m in range(3):
            for n in range(3):
                i, j = floor(x + 0.4 * lay) + m - 1, floor(y + 0.6 * lay) + n - 1
                a, b = (i + 4) % 4, (j + 4) % 4
                s = 4221 + 9 * lay
                if rnd(a, b, s) < 0.72:
                    dx, dy = x + 0.4 * lay - i - 0.2 - 0.6 * rnd(a, b, s + 1), y + 0.6 * lay - j - 0.2 - 0.6 * rnd(a, b, s + 2)
                    q, th = hypot(dx, dy), atan2(dy, dx)
                    c = 0.35 + 0.65 * rnd(a, b, s + 3)
                    k = th * 11 / 6.2832 * (1 if c < 0.6 else 1.6363)
                    g = abs(k - round(k)) * 2
                    k2 = k * 2 + 0.5
                    g2 = abs(k2 - round(k2)) * 2
                    far = c * (0.98 - 0.16 * g ** 3 - 0.1 * g2 ** 3 + 0.05 * noise(x, y, 0.2, 0.2, 4240))
                    e = far - q
                    if e > 0:
                        z = 0.2 + 0.07 * lay + 0.1 * rnd(a, b, s + 4) + 0.16 * smoothstep(e, 0, 0.1) * (1 - 0.5 * g ** 4) - 0.12 * smoothstep(e, 0.15, 0.5)
                        if z > best:
                            best, fa, ed = z, clamp(1 - e / 0.45, 0, 1), smoothstep(e, 0.05, 0)
    return best, fa, ed
f    = sunburst()
on   = f.h.smoothstep(0.03, 0.15)
ap   = scatter(count=900, shape="disc", size=0.013, scale=(0.35, 1), profile="dome", softness=1, outline="clean", density=on * (1 - f.far.smoothstep(0.55, 0.85)), seed=4241)
keep_ap = ap.height.smoothstep(0.02, 0.1) * (plates - tile_random(ap.id, seed=4242).value).smoothstep(-0.01, 0.01)
cr   = worley(scale=60, bend=0.5, seed=4243).border.smoothstep(0, 0.35)
d    = fine_detail(size=0.03, specks=0.45, pits=0.4, seed=4244)
soft = fbm(freq=5, octaves=6, seed=4245)
rock = palette(colors=[(0, "#a8a294"), (0.5, "#c0b9a8"), (0.85, "#8d877a"), (1, "#d0cabb")], size=0.1, seed=4246) * (0.5 + 0.8 * d.tone)
thal = mix(mix("#c9861f", "#e8b63a", f.far), "#a9a040", soft.smoothstep(0.55, 0.75) * 0.5) * (0.66 + 0.2 * cr + 0.4 * d.tone)
plate = mix("#c25a14", "#dd8a2c", ap.height.smoothstep(0.8, 0.2)) * (0.75 + 0.4 * d.tone)
material(relief=0.05 * (0.5 + depth), tile_size=0.1, base=surface(albedo=mix(mix(rock, thal, on), plate, keep_ap), roughness=0.78, height=mix(0.16 * soft + 0.05 * d.height, f.h + 0.04 * cr, on) + keep_ap * (0.16 * ap.height.smoothstep(0, 0.35) - 0.08 * ap.height.smoothstep(0.45, 0.9))), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
