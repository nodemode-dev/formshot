# Monkey puzzle trunk, 80 cm across: elephant-grey araucaria trunk in stacked rings, wrinkled and pinched, with rows of lens-shaped leaf scars

rough_skin = 0.5   # wrinkles
rain = 0.08        # wet after rain
@pixel(units=8, out="h scar crease")
def rings_of(x, y):
    py = y + 0.16 * noise(x, y, 4, 2.5, 771) + 0.05 * fbm(x, y, 0.8, 0.5, 772, 3)
    j = floor(py)
    t = py - j
    b = (j + 16) % 8
    ring = 1 - abs(2 * t - 1) ** 3
    px = x + rnd(b, 0, 773) * 8
    k = floor(px)
    sc = 0
    for m in range(3):
        c = k + m - 1
        a = (c + 24) % 8
        dx, dy = px - c - 0.25 - 0.5 * rnd(a, b, 774), t - 0.5
        if rnd(a, b, 775) < 0.75:
            sc = max(sc, 1 - (abs(dx) / 0.42) ** 1.4 - (abs(dy) / 0.17) ** 1.4)
    return ring, max(sc, 0), smoothstep(min(t, 1 - t), 0.09, 0.0)
s    = rings_of()
cr   = fractures(scale=11, width=0.004, wiggle=0.8, branches=0.7, detail=40, seed=776)
wr   = warp(aniso_noise(scale=(14, 110), octaves=4, gain=0.7, seed=777), amount=0.03, freq=6, seed=778)
d    = fine_detail(size=0.03, specks=0.35, pits=0.4, cracks=0.3, seed=779)
sc   = s.scar.smoothstep(0.02, 0.2)
edge = s.scar.smoothstep(0.0, 0.08) * (1 - s.scar.smoothstep(0.1, 0.3))
skin = palette(colors=[(0, "#77726b"), (0.45, "#918b82"), (0.8, "#635d56"), (1, "#87897a")], size=0.12, seed=780) * (0.45 + 0.25 * s.h + 0.6 * d.tone)
col  = mix(mix(mix(skin, "#9c7f66", sc * 0.6), "#3b342d", max(s.crease * 0.8, cr.depth * 0.7 * rough_skin)), "#57483b", edge * 0.5)
material(relief=0.045, tile_size=0.8, base=surface(albedo=col, roughness=0.85, height=0.62 * s.h - 0.14 * sc + 0.1 * edge - 0.14 * cr.depth * rough_skin + 0.12 * wr * rough_skin + 0.04 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
