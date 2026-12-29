# Aspen bark, 60 cm across: greenish cream skin with black eye-shaped scars that look back at you, chalky bloom and small warts

eyes = 0.6         # how many eyes
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="black lid iris")
def look_back(x, y):
    bl, li, ir = 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a, b = (i + 4) % 4, (j + 4) % 4
            if rnd(a, b, 681) < 0.15 + 0.75 * eyes:
                c = 0.32 + 0.3 * rnd(a, b, 682)
                dx = (x - i - 0.3 - 0.4 * rnd(a, b, 683)) / c
                dy = (y - j - 0.3 - 0.4 * rnd(a, b, 684)) / c + 0.12 * dx * dx
                dy += 0.05 * fbm(x, y, 0.25, 0.25, 685, 4)
                lens = 0.42 * max(1 - dx * dx, 0)
                e = lens - abs(dy)
                if abs(dx) < 1.25:
                    top = 0.62 * max(1.35 - dx * dx, 0) - 0.12
                    li = max(li, smoothstep(abs(abs(dy) - 0.8 * top - 0.03 * dx), 0.11, 0.03) * smoothstep(abs(dx), 1.2, 0.7) * (1 if dy < 0 else 0.55))
                if abs(dx) < 1:
                    bl = max(bl, smoothstep(e, 0.0, 0.05))
                    ir = max(ir, smoothstep(hypot(dx, dy), 0.27, 0.2))
    return bl, li, ir
e    = look_back()
soft = fbm(freq=3, octaves=6, gain=0.6, seed=686)
wart = scatter(count=300, shape="disc", size=0.006, scale=(0.3, 1), seed=687)
wr   = aniso_noise(scale=(6, 90), octaves=4, gain=0.7, seed=688)
d    = fine_detail(size=0.03, specks=0.4, pits=0.2, cracks=0.15, seed=689)
skin = mix(mix("#b9bd96", "#d9d9bd", soft), "#e8e6d8", fbm(freq=5, octaves=6, seed=690).smoothstep(0.5, 0.7) * 0.7) * (0.7 + 0.45 * d.tone)
ink  = max(e.black * (1 - 0.5 * e.iris), 0.85 * e.lid)
col  = mix(mix(skin, "#2c2823", (ink * (0.75 + 0.5 * d.tint)).clamp()), "#6b5d4d", max(wart.height * 0.8, e.iris * e.black * 0.55))
material(relief=0.014 * (0.5 + depth), tile_size=0.6, base=surface(albedo=col, roughness=0.62 + 0.25 * ink, height=0.4 + 0.2 * soft + 0.3 * e.lid - 0.22 * e.black + 0.25 * e.iris * e.black + 0.15 * wart.height + 0.05 * wr + 0.05 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
