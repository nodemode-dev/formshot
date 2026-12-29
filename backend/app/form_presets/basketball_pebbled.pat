# Basketball, 20 cm across: orange pebbled rubber skin, black sunken seams crossing in curves, handled shine and court dust
worn = 0.4         # shine from handling
gloss = 0.5        # how glossy it is
@pixel(units=4, out="d")
def seams_(x, y):
    d1 = abs(x - 2 - 0.0) / 1
    d2 = abs(y - 2)
    c = 1.15 + 0.0
    d3 = abs(abs(x - 2) - (0.75 + 0.45 * cos(1.5708 * (y - 2)) * -1 + 0.35))
    d3b = d3 / sqrt(1 + (0.45 * 1.5708 * sin(1.5708 * (y - 2))) ** 2)
    return min(min(d1, d2), d3b)
s    = seams_()
peb  = scatter(count=7500, size=0.0085, scale=(0.75, 1), evenness=0.85, softness=1, seed=213)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=223)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=233)
gr   = s.d.smoothstep(0.07, 0.04)
sh   = (0.6 * soft + 0.3 * peb.height - 0.55 + 0.3 * worn).smoothstep(0, 0.3)
dust = (soft * 0.5 + 0.5 * fine - 0.52).smoothstep(0, 0.1)
material(relief=0.004, tile_size=0.2, base=surface(albedo=mix(mix(mix("#a84d1c", "#d57a35", 0.55 * peb.height + 0.3 * soft + 0.15 * fine), "#e0b48c", dust * 0.3 * (1 - peb.height)), "#232222", gr),
    roughness=((mix(0.62 - 0.25 * sh, 0.5, gr)) * (1.5 - gloss)).clamp(0.02, 1), height=0.35 + 0.4 * peb.height * (1 - gr) - 0.35 * gr + 0.05 * soft))
