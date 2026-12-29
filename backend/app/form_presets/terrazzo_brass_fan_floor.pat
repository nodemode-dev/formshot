# Terrazzo fans with brass strips, 1.6 m across: scallops of sage, rose and cream terrazzo parted by thin brass lines, polished hotel lobby
polish = 0.7       # how shiny the ground stone is
vary   = 0.4       # how much one piece differs from the next
shades = ["#8f9f8a", "#c79a8b", "#d9cfba", "#3f4a48"]
chips_ = ["#e0dacb", "#3a3b3b", "#a8573f", "#c9b48c", "#6f7f78"]
@pixel(units=4, out="height id kind_color chip chip_color strip")
def lay(x, y):
    strip = 0
    n = floor(2 * y)
    off = 0.5 * ((n + 16) % 2)
    i = floor(x - off)
    if hypot(x - off - i - 0.5, y - n * 0.5) > 0.5:
        n = n + 1
        off = 0.5 * ((n + 16) % 2)
        i = floor(x - off)
    u, v = x - off - i - 0.5, y - n * 0.5
    r = hypot(u, v)
    a = atan2(v, u) * 7 / 3.1415927
    e = 0.5 - r
    if v < 0:
        e = min(e, 9)
    if r > 0.17 and v > 0:
        e = min(min(e, r - 0.17), abs(a - floor(a + 0.5)) / 7 * 3.1415927 * r)
    elif v > 0:
        e = min(e, 0.17 - r)
    k = 3 * (r < 0.17) + (n + 16) % 2 * (r >= 0.17)
    me = 1 + (i + 8) % 4 + 4 * ((n + 16) % 8) + 32 * (r < 0.17)
    d1, w1 = cells(x, y, 0.05, 649)
    d2, w2 = cells(x, y, 0.022, 607)
    a = smoothstep(d1, 0.0050, 0.0065) * (w1 > 0.8)
    b = smoothstep(d2, 0.0022, 0.0035) * (w2 > 0.72)
    w = w1 * 7.3 - floor(w1 * 7.3)
    if a < 0.5:
        w = w2 * 5.7 - floor(w2 * 5.7)
    return smoothstep(e, 0.006, 0.018000000000000002), me, shades[k], max(a, b), chips_[floor(w * 5)], strip
t    = lay()
r    = tile_random(t.id, seed=13).value
d    = fine_detail(size=0.03, specks=0.4, pits=0.35, seed=572)
walk = fbm(freq=4, octaves=7, gain=0.62, seed=194)
paste = t.kind_color * (0.8 + 0.4 * d.tone) * (1 + vary * (r - 0.5))
stone = t.chip_color * (0.75 + 0.5 * d.tint)
floor_ = mix(paste, stone, t.chip)
joint = mix("#b08a45", "#d0aa62", d.tone)
seam = 1 - t.height * (1 - t.strip)
material(relief=0.0012, tile_size=1.6, base=surface(albedo=mix(floor_, joint, seam), metallic=seam.threshold(0.5), 
    roughness=mix(0.55 - 0.42 * polish + 0.12 * walk + 0.05 * d.tone - 0.03 * t.chip, 0.3, seam), height=0.6 + 0.12 * seam + 0.05 * t.chip + 0.06 * d.height))
