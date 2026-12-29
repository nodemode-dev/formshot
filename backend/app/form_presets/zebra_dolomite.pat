# Zebra dolomite, 50 cm across: grey rock split into stripes of white spar that open and close like lenses with toothed crystal walls

spar = 0.45        # how much white spar there is
@pixel(units=12, out="s row")
def stripes(x, y):
    t = y + 0.7 * fbm(x, y, 6, 4, 331, 3) + 0.15 * fbm(x, y, 1.2, 1.2, 332, 3)
    k = floor(t)
    f = abs(t - k - 0.5) * 2
    r = (k + 24) % 12
    open_ = 0.45 + 0.55 * noise(x, r * 3.7, 2.4, 1, 333) + 0.2 * noise(x, r * 5.1, 0.7, 1, 334)
    tooth = abs((x * 3 + r * 0.37 - floor(x * 3 + r * 0.37)) - 0.5)
    return open_ - f - 0.22 * tooth - 0.12 * noise(x, y, 0.2, 0.2, 336), r + 1
s = stripes()
d = fine_detail(size=0.02, specks=0.45, pits=0.12, seed=338)
cut = 0.35 - 0.7 * spar
white = (s.s - cut).smoothstep(0, 0.04)
seam = 1 - abs(s.s - cut - 0.42).smoothstep(0, 0.05)
flash = worley(scale=44, bend=0.2, seed=339)
sparry = mix("#d8d4ca", "#f0ede6", tile_random(flash.id, seed=340).value)
grey = palette(colors=[(0, "#6b6863"), (0.5, "#7c7871"), (0.85, "#58554f")], size=0.07, seed=341)
stone = mix(grey, mix(sparry, "#a88b63", 0.6 * seam * white), white) * (0.62 + 0.76 * d.tone)
material(relief=0.003, tile_size=0.5, base=surface(albedo=stone, roughness=mix(0.55, 0.22, white) + 0.14 * d.tone, height=0.5 + 0.12 * d.height + 0.1 * white - 0.25 * seam * white))
