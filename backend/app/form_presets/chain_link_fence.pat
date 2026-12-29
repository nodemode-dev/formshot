# Chain-link fence, 40 cm across: zigzag wires hooked round each other, zinc dull, open air behind
@pixel(units=4, out="height id side")
def link(x, y):
    best, me, sd = 0, 0, 0
    w = 0.055
    for k in range(2):
        for m in range(3):
            c = x + y
            o = x - y
            if k == 1:
                c, o = x - y, x + y
            i = floor(c + 0.5) + m - 1
            d = (c - i) * 0.7071
            if abs(d) < w:
                s = o + 0.5
                over = cos(3.14159 * (o + i))
                h = 0.5 + 0.18 * over * (1 - 2 * k) + 0.3 * sqrt(1 - (d / w) ** 2)
                if h > best:
                    best, me, sd = h, 1 + (i + 32) % 8 + 8 * k, d / w
    return best, me, sd
l    = link()
rust = 0.3         # rust at the crossings
on   = l.height.smoothstep(0.1, 0.35)
d    = fine_detail(size=0.02, specks=0.35, pits=0.25, seed=1)
red  = (fbm(freq=8, octaves=8, gain=0.7, seed=2) - 0.72 + 0.4 * rust).smoothstep(0, 0.12) * on
iron = on.threshold(0.5) * (1 - red.threshold(0.5))
material(relief=0.045, tile_size=0.4, base=surface(albedo=mix(mix("#9da2a4", "#c2c6c8", d.tone), mix("#6d3d24", "#a0623c", d.tone), red.threshold(0.5)), metallic=iron, roughness=0.46 + 0.16 * d.tone + 0.2 * red, height=l.height + 0.01 * d.height * on, opacity=on))
