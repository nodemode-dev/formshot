# Sunburst-matched walnut, 1 m across: sixteen wedges of figured veneer meeting at the middle like a round table top
figure= 0.6  # contrast of the figure
gloss = 0.6  # polish
@pixel(units=1, out="wave hair joint far")
def table(x, y):
    u, v = x - 0.5, y - 0.5
    r = hypot(u, v)
    a = atan2(v, u) / 6.28319 * 16 + 16
    s = floor(a)
    f = a - s
    if s % 2 > 0.5:
        f = 1 - f
    b = f * r * 0.39
    p = r + 0.35 * b + 0.03 * noise(r, b, 0.12, 0.06, 761)
    big = max(abs(u), abs(v)) * 2
    w = 0.5 + 0.5 * sin(p * 6.28319 * 9 + 5 * fbm(r, b, 0.3, 0.05, 762, 4, 0.55))
    return w, 0.5 + 0.5 * fbm(r, b, 0.3, 0.004, 763, 5, 0.75), smoothstep(min(f, 1 - f) * r * 0.39, 0.0012, 0.0003), big
f    = table()
t    = (0.5 + (f.wave - 0.5) * figure + 0.5 * (f.hair - 0.5)).clamp()
wood = ramp(t, [(0.05, "#3c2416"), (0.4, "#6a4328"), (0.7, "#96683f"), (1, "#bf935f")])
band = f.far.smoothstep(0.93, 0.932)
line = band - f.far.smoothstep(0.945, 0.947)
wood = mix(mix(wood, "#21150e", f.joint * 0.5), ramp(f.hair, [(0.2, "#33201a"), (0.8, "#5a372a")]), band)
wood = mix(wood, "#dcc08a", line)
material(relief=0.0004, tile_size=1, base=surface(albedo=wood, roughness=0.4 - 0.28 * gloss + 0.06 * f.hair, height=0.5 + 0.06 * f.hair + 0.08 * f.wave * figure))
