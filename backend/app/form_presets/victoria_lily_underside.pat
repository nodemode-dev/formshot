# Giant water lily, underside, 1.2 m across: the crimson underside of a Victoria lily pad: tall ribs raying out, joined by cross walls like a cast-iron roof, all spiny

spiny = 0.6        # spines on the ribs
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=6, out="main cross fine sp")
def girders(x, y):
    dx, dy = x - 3, y - 3
    dx -= 6 * round(dx / 6)
    dy -= 6 * round(dy / 6)
    r = hypot(dx, dy)
    ax = 6.2832 / 6
    fx, fy = 3 / 3.14159 * sin(dx / 6 * 6.2832), 3 / 3.14159 * sin(dy / 6 * 6.2832)
    rr = sqrt(max(3 - 1.5 * cos(dx * ax) - 1.5 * cos(dy * ax), 0.0001)) * 1.75
    th = atan2(fy, fx)
    k = th * 12 / 6.2832 + 0.5
    g = abs(k - round(k)) * rr * 0.5236
    k2 = th * 24 / 6.2832 + 0.5
    g2 = abs(k2 - round(k2)) * rr * 0.2618
    main = smoothstep(g, 0.11, 0.03)
    main = max(main, 0.8 * smoothstep(g2, 0.08, 0.02) * smoothstep(rr, 1.1, 1.3))
    c = rr * 2.1 + 0.25 * abs(k - round(k)) + 0.12 * noise(x, y, 0.8, 0.8, 2881)
    cr = smoothstep(abs(c - round(c)), 0.12, 0.03)
    c2 = rr * 6.3 + 0.5 * noise(x, y, 0.4, 0.4, 2882)
    return main, cr, smoothstep(abs(c2 - round(c2)), 0.2, 0.05), rr
g    = girders()
cel  = worley(scale=30, bend=0.4, seed=2883)
sp   = scatter(count=700, shape="disc", size=0.007, scale=(0.4, 1), profile="cone", softness=1, outline="clean", density=max(g.main, 0.7 * g.cross), seed=2884)
d    = fine_detail(size=0.02, specks=0.35, pits=0.2, seed=2885)
soft = fbm(freq=4, octaves=5, seed=2886)
skin = mix(mix("#5e1f33", "#8f3a4a", soft), "#6f6a3a", fbm(freq=5, octaves=5, seed=2887).smoothstep(0.5, 0.75) * 0.6) * (0.65 + 0.4 * d.tone + 0.25 * cel.border.smoothstep(0, 0.4))
rib  = mix("#a8505a", "#d79a84", d.tone)
line = max(g.main, 0.7 * g.cross)
col  = mix(mix(skin, "#a5605e", (0.09 - cel.border).smoothstep(0, 0.07) * 0.4), rib, line)
col  = mix(col, "#e9cfae", sp.height * spiny)
material(relief=0.055 * (0.5 + depth), tile_size=1.2, base=surface(albedo=col, roughness=0.42 + 0.15 * d.tone, height=max(0.75 * g.main, 0.42 * g.cross) + 0.06 * g.fine + 0.05 * cel.border.smoothstep(0, 0.4) + 0.28 * sp.height * spiny), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
