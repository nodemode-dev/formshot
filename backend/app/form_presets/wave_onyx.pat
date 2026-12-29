# Wave onyx, 80 cm across: translucent green and cream cave onyx laid down in even waves, a rusty line now and then

rust = 0.45        # rusty lines between the waves
@pixel(units=8, out="t")
def swell(x, y):
    a = 6.2832 / 8
    w = 0.55 * sin(a * 3 * x + 0.8 * sin(a * y)) * (0.6 + 0.4 * sin(a * 2 * y))
    c = 0.22 * abs(sin(a * 5 * x + 0.6 * noise(x, y, 4, 4, 591))) * (0.5 + 0.5 * sin(a * 3 * y + 1))
    return y + w + c + 0.05 * fbm(x, y, 1.2, 1.2, 592, 3)
@pixel(units=8, out="kind fine line")
def coats(x, y, t):
    k = floor(t * 4 + 0.7 * sin(t * 6.2832 / 2))
    f = t * 4 + 0.7 * sin(t * 6.2832 / 2) - k
    n = (k + 320) % 32
    return rnd(n, 0, 593) * 0.7 + 0.3 * f, 0.5 + 0.5 * noise(x, t, 4, 0.05, 594), smoothstep(f, 0.12, 0) * (rnd(n, 1, 595) > 0.55)
c = coats(swell())
d = fine_detail(size=0.012, specks=0.15, pits=0.03, seed=596)
cloud = fbm(freq=5, octaves=7, gain=0.6, seed=597)
glass = ramp(0.75 * c.kind + 0.2 * c.fine + 0.15 * cloud, [(0.12, "#5f7f5a"), (0.3, "#8faf82"), (0.5, "#bfcfa6"), (0.7, "#e2e2c8"), (0.9, "#a8c19a")])
stone = mix(glass, "#a4602f", rust * c.line * (0.5 + cloud)) * (0.78 + 0.44 * d.tone)
material(relief=0.0004, tile_size=0.8, base=surface(albedo=stone, roughness=0.06 + 0.06 * cloud, height=0.5 + 0.07 * d.height + 0.03 * c.fine))
