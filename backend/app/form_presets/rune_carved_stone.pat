# Rune stone, 1.2 m across: dark weathered blocks with cut signs, blue light deep in the strokes, lichen on the faces
glow = 0.6         # light in the runes
t    = tiles(count=(3, 3), row_offset=0.5, gap=0.012, bevel=0.016, height_var=0.2, size_var=0.1, wear=0.7, seed=1)
@pixel(units=1, out="cut")
def rune(x, y):
    u, v, me = (t.uv.x - 0.5) * 2.4, (t.uv.y - 0.5) * 2.4, t.id
    u += 0.03 * noise(x, y, 0.03, 0.03, 4)
    d, q = line(u, v, 0, -0.62, 0, 0.62)
    best = d
    for k in range(4):
        side = 1
        if rnd(me, k, 5) > 0.5:
            side = -1
        a = -0.62 + 0.31 * floor(rnd(me, k, 6) * 4)
        b = a + 0.31 * (1 - 2 * (rnd(me, k, 7) > 0.6))
        d, q = line(u, v, 0, a, side * 0.4, b)
        best = min(best, d)
        if rnd(me, k, 8) > 0.6:
            d, q = line(u, v, side * 0.4, b, side * 0.4 * (rnd(me, k, 9) > 0.5), b + 0.31)
            best = min(best, d)
    return smoothstep(best, 0.075, 0.03)
c    = rune()
d    = fine_detail(id=t.id, size=0.04, specks=0.45, pits=0.45, cracks=0.3, seed=2)
lump = fbm(freq=12, octaves=6, gain=0.62, seed=3)
stone = palette(id=t.id, colors=[(0, "#55585c"), (0.5, "#6b6d6f"), (0.8, "#46494e"), (1, "#7d7b76")], size=0.12, seed=4) * (0.5 + d.tone)
lich = colonies(size=0.05, amount=0.08, lobes=0.8, edge=0.8, form="rosette", porosity=0.3, seed=5)
col  = mix(mix(stone, "#8f9a78", lich.mask * 0.6), "#24282e", max(t.edge.smoothstep(0.6, 1), 0.75 * c.cut))
fade = 0.45 + 0.55 * fbm(freq=6, octaves=4, seed=6)
material(relief=0.028, tile_size=1.2, base=surface(albedo=col, roughness=0.84 + 0.05 * d.tone, height=0.7 * t.height + 0.16 * lump + 0.06 * d.height - 0.3 * c.cut, emissive="#3fa9ff" * c.cut.pow(2) * fade * glow * 5))
