# Graphic granite, 12 cm across: cream feldspar written full of grey quartz strokes, like rows of old wedge writing

writing = 0.55     # how thick the strokes are
@pixel(units=12, out="ink id")
def runes(x, y):
    x, y = x + 0.12 * fbm(x, y, 3, 3, 521, 3), y + 0.12 * fbm(x, y, 3, 3, 522, 3)
    ink, who = -9, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 24) % 12, (j + 24) % 12
            block = floor(u / 4) + 3 * floor(v / 4)
            px, py = x - i - 0.5 - 0.35 * (rnd(u, v, 523) - 0.5), y - j - 0.5 - 0.35 * (rnd(u, v, 524) - 0.5)
            a = 1.5708 * floor(rnd(u, v, 525) * 1.4) + 0.5 + 0.9 * rnd(block, 0, 526)
            qx, qy = px * cos(a) + py * sin(a), py * cos(a) - px * sin(a)
            l = 0.32 + 0.3 * rnd(u, v, 527)
            e1 = 0.13 * (1 - 0.6 * (qx / l + 0.4)) - abs(qy)
            e1 = min(e1, l - abs(qx))
            side = l * (rnd(u, v, 528) - 0.4)
            e2 = min(0.085 - abs(qx - side - 0.4 * qy), min(qy + 0.02, 0.42 * rnd(u, v, 529) + 0.08 - qy))
            e = max(e1, e2)
            if e > ink:
                ink, who = e, 1 + u + 12 * v
    return ink, who
r = runes()
d = fine_detail(size=0.02, specks=0.35, pits=0.08, seed=531)
ink = (r.ink + 0.1 * writing - 0.05).smoothstep(0, 0.02)
perth = warp(aniso_noise(scale=(8, 60), octaves=3, gain=0.6, seed=532), amount=0.03, freq=3, seed=533)
spar = mix("#d9bfa0", "#ecdcc4", perth) 
quartz = mix("#6e6b69", "#a09b96", tile_random(r.id, seed=534).value)
stone = mix(spar, quartz, ink) * (0.64 + 0.72 * d.tone)
material(relief=0.001, tile_size=0.12, base=surface(albedo=stone, roughness=mix(0.3, 0.14, ink) + 0.12 * d.tone, height=0.5 + 0.1 * d.height + 0.06 * ink))
