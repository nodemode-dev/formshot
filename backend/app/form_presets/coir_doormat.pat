# Coir doormat, 60 cm across: stiff coconut bristles standing in dense tufts, printed black border and stripes, sandy dirt between the fibres
dirty = 0.4        # sand trodden in
p    = pile(count=64, kind="cut", lean=0.25, angle=250, stray=0.9, clump=0.35, splay=0.9, fibres=9, twist=0.2, uneven=0.7, seed=301)
r    = tile_random(p.id, seed=302).value
@pixel(units=60, out="out")
def print_(x, y):
    a, b = abs(x - 30) + 0.45 * noise(x, y, 0.7, 0.7, 303), abs(y - 30) + 0.45 * noise(x, y, 0.7, 0.7, 304)
    m = max(a, b)
    s = 1 if (m > 23.5 and m < 26) or (m > 20.5 and m < 21.6) else 0
    if m < 18 and abs((y + abs((x % 12) - 6) * 0.9) % 12 - 6) < 1.5:
        s = 1
    return s
ink  = print_()
fuzz = fbm(freq=150, octaves=4, gain=1.0, seed=305)
coir = ramp((0.6 * r + 0.4 * fuzz).clamp(), [(0, "#8a5a2c"), (0.4, "#b07c42"), (0.75, "#c9975a"), (1, "#dcb47a")])
sand = fbm(freq=7, octaves=7, gain=0.7, seed=306).smoothstep(0.42, 0.62) * p.gap
col  = mix(coir, "#33302e" * (0.8 + 0.6 * fuzz), 0.92 * ink) * (0.35 + 0.8 * p.tone)
material(relief=0.024, tile_size=0.6, base=surface(albedo=mix(col, "#b7a27c", sand * dirty), roughness=0.9 + 0.06 * fuzz, height=p.height))
