# Curtain-wall glass, 3 m across: tinted panes between slim black mullions, slight pillow in every sheet, blinds half seen inside
@pixel(units=6, out="bar id px py")
def panes(x, y):
    i, j = floor(x / 1.5), floor(y / 3)
    a, b = x / 1.5 - i, y / 3 - j
    e = min(min(a, 1 - a) * 1.5, min(b, 1 - b) * 3)
    mid = abs(b - 0.72) * 3
    return max(smoothstep(e, 0.055, 0.045), smoothstep(mid, 0.035, 0.028)), 1 + i + 4 * j + 8 * (b > 0.72), a - 0.5, b - 0.5
p    = panes()
r, q = tile_random(p.id, seed=1).value, tile_random(p.id, seed=2).value
rain = 0.35        # dried rain on the glass
slat = waves(shape="triangle", freq=(0, 64)).smoothstep(0.2, 0.6)
blind = (q - 0.45).smoothstep(0, 0.001) * (0.5 - p.py - r).smoothstep(0, 0.005)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=3)
run  = aniso_noise(scale=(80, 5), octaves=5, gain=0.7, seed=4).smoothstep(0.55, 0.8) * rain
glass = mix("#1f3a44", "#355c66", 0.6 * r + 0.4 * soft)
glass = mix(glass, "#8fa3a3" * (0.55 + 0.45 * slat), blind * 0.6)
pillow = 1 - (p.px * p.px + p.py * p.py) * 2.2
material(relief=0.01, tile_size=3.0, base=surface(albedo=mix(mix(glass, "#a9b0ac", run * 0.35), "#25282a", p.bar), roughness=mix(0.03 + 0.25 * run, 0.42, p.bar), height=mix(0.25 + 0.12 * pillow, 0.95, p.bar)))
