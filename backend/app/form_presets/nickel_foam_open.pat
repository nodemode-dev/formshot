# Open-cell nickel foam, 1 cm across: a sponge of rounded metal struts, cell behind cell, fading into the dark
strut = 0.07       # thickness of the struts (0.04 to 0.11)
@pixel(units=5, out="height layer")
def form(x, y):
    best, la = 0, 9
    for k in range(3):
        ox, oy = 0.4 * k, 0.7 * k
        s = 1.0
        d, who = cells((x + ox + 0.05 * noise(x, y, 0.4, 0.4, 665)) % 5, (y + oy) % 5, 1.0, 672 + 10 * k)
        w = strut * (1 + 0.5 * noise(x, y, 0.5, 0.5, 679 + k))
        if d < w * 1.6 and la > 8:
            u = d / (w * 1.6)
            best, la = 1 - 0.36 * k - 0.16 * (1 - sqrt(1 - u * u)) + 0.08 * who, k
    return max(best, 0), min(la, 3) / 3
m    = form()
fine = fbm(freq=60, octaves=5, gain=0.75, seed=686)
soft = fbm(freq=5, octaves=7, gain=0.65, seed=693)
dark = 0.6         # shade in the depth
material(relief=0.14, tile_size=0.01, base=surface(albedo=mix(mix("#aaa69c", "#dbd7cd", 0.6 * fine + 0.4 * soft), "#38352f", (m.layer * (0.5 + dark)).clamp().pow(1.4)), metallic=(0.95 - m.layer).threshold(0), roughness=0.26 + 0.16 * fine + 0.3 * m.layer, height=m.height + 0.015 * fine))
