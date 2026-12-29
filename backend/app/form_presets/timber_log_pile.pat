# Sawn log pile, 3 m across: big round logs stacked at the forest road, chainsaw arcs over the rings, rough bark collars
age   = 0.4  # grey and cracked with age
@helper
def endgrain(p, q, me, dens):
    """growth rings of a sawn end: p, q from the pith; ring 0..1, distance, direction"""
    r = hypot(p, q * (0.88 + 0.24 * rnd(me, 1, 71)))
    r += 0.05 * noise(p + 3.7 * me, q, 0.9, 0.9, 72) + 0.012 * noise(p + 1.9 * me, q, 0.2, 0.2, 73)
    s = r * dens + 0.6 * noise(r * 5 + me, 0.5, 1, 9, 74)
    f = s - floor(s)
    return smoothstep(f, 0.15, 0.85) * (1 - smoothstep(f, 0.9, 1)), r, atan2(q, p) / 6.28319 + 0.5

@helper
def split_(ang, r, me, R):
    """drying cracks from the pith outwards"""
    c = 0
    for k in range(5):
        a = rnd(me, 10 + k, 75) + 0.012 * noise(r * 6, k + 0.5, 1, 1, 76)
        d = abs(ang - a - round(ang - a)) * 6.28319 * r
        w = R * 0.035 * rnd(me, 20 + k, 75) ** 2 * smoothstep(r, 0.02 * R, 0.4 * R) * smoothstep(r, R, 0.5 * R)
        c = max(c, smoothstep(d, w + 0.002, w * 0.4) * (w > 0.0015))
    return c


@pixel(units=5, out="d id ring crack skin saw core")
def stack(x, y):
    z = y * 6 / 5
    d, me, p, q, R = 9, 0, 0, 0, 1
    for m in range(-1, 2):
        for n in range(-1, 2):
            j = floor(z) + n
            i = floor(x - 0.5 * (j % 2)) + m
            k = i % 5 + 5 * (j % 6)
            S = 0.4 + 0.115 * rnd(k, 1, 86)
            dx, dy = x - i - 0.5 - 0.5 * (j % 2) - 0.1 * (rnd(k, 2, 86) - 0.5), y - (j + 0.5) * 5 / 6 - 0.08 * (rnd(k, 3, 86) - 0.5)
            c = hypot(dx, dy * (0.93 + 0.14 * rnd(k, 4, 86))) - S + 0.02 * noise(x + k, y, 0.25, 0.25, 87)
            if c < d:
                d, me, p, q, R = c, 1 + k, dx, dy, S
    g, r, w = endgrain(p / R + 0.2 * (rnd(me, 5, 86) - 0.5), q / R + 0.2 * (rnd(me, 6, 86) - 0.5), me, 12)
    a = 3 * rnd(me, 7, 86)
    s = (p * cos(a) + q * sin(a) + 0.35 * (p * sin(a) - q * cos(a)) ** 2) * 26 + noise(x, y, 0.3, 0.3, 88)
    return d, me, g, split_(w, r, me, 1), smoothstep(-d, 0.055, 0.045), 0.5 + 0.5 * sin(s * 3), smoothstep(r, 0.62, 0.55)
b    = stack()
r, s = tile_random(b.id, seed=1760).value, tile_random(b.id, seed=4114).value
f    = fine_detail(id=b.id, size=0.02, specks=0.4, pits=0.3, seed=6180)
top  = b.d.smoothstep(0, -0.02)
pale = mix("#ddb67e", "#b98649", b.ring * 0.8)
red  = mix("#c17a47", "#8f4d2a", b.ring * 0.8)
wood = mix(mix(pale, red, b.core * (0.3 + 0.7 * s)), mix("#a69a88", "#786b5b", b.ring), (age * (0.4 + r)).clamp()) * (0.6 + 0.55 * f.tone + 0.12 * b.saw)
wood = mix(mix(wood, mix("#33271f", "#6b5645", f.tone), b.skin), "#20160f", b.crack)
material(relief=0.06, tile_size=3, base=surface(albedo=mix("#38302a", wood, top), roughness=0.87, height=top * (0.5 + 0.35 * r + 0.02 * b.saw + 0.08 * f.height + 0.08 * b.skin * f.tone - 0.12 * b.crack)))
