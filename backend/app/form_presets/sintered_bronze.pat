# Sintered bronze, 5 mm across: filter bronze, little balls fused at their necks with open pores between, brown in the depths
oxide = 0.4        # brown in the pores
@pixel(units=9, out="height id")
def form(x, y):
    best, me = 0, 0
    for lay in range(3):
        ox, oy = 0.37 * lay, 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(x + ox) + m - 1, floor(y + oy) + n - 1
                c = (i + 9) % 9 + 9 * ((j + 9) % 9)
                dx, dy = x + ox - i - 0.5 - 0.5 * (rnd(c, 1 + lay, 42) - 0.5), y + oy - j - 0.5 - 0.5 * (rnd(c, 2 + lay, 49) - 0.5)
                R = 0.42 + 0.2 * rnd(c, 3 + lay, 56)
                r = hypot(dx, dy) / R
                if r < 1:
                    z = 0.62 - 0.26 * lay + 0.62 * R * sqrt(1 - r * r) + 0.1 * rnd(c, 4 + lay, 63)
                    if z > best:
                        best, me = z, 1 + c + 81 * lay
    return best, me
m    = form()
r    = tile_random(m.id, seed=70).value
neck = m.height.blur(0.006)
h    = max(m.height, neck * 0.97)
d    = fine_detail(size=0.015, specks=0.3, pits=0.25, seed=77)
low  = (0.75 - h).smoothstep(0, 0.35)
material(relief=0.1, tile_size=0.005, base=surface(albedo=mix(mix("#b0784a", "#dcaa78", 0.5 * r + 0.5 * d.tone), "#5e4430", (low * (0.5 + oxide)).clamp()), metallic=1, roughness=0.28 + 0.16 * d.tone + 0.3 * low, height=h + 0.02 * d.height))
