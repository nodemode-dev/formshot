# Threaded rods, 8 cm across: yellow-zinc studding stacked side by side, rolled thread running round every bar, flats dulled with grease
grease = 0.35      # dark grease between the turns
@pixel(units=6, out="height id crest turn_")
def form(x, y):
    x, y = (x + 0.35) % 6, y
    i = floor(x)
    u = (x - i - 0.5) * 2.02
    c = i % 6
    if abs(u) >= 1:
        return 0, 0, 0, 0
    t = y * 3 + asin(u) / 6.2832 + rnd(c, 1, 32)
    k = floor(t)
    f = abs(2 * (t - k) - 1)
    cr = smoothstep(f, 0.12, 0.85)
    z = sqrt(1 - u * u * 0.98) * (0.84 + 0.16 * cr)
    return z, 1 + c, smoothstep(f, 0.8, 0.95), k % 18
m    = form()
r    = tile_random(m.id, seed=39).value
soft = fbm(freq=7, octaves=8, gain=0.67, seed=46)
fine = fbm(freq=100, octaves=3, gain=0.9, seed=53)
irid = (soft + 0.3 * r + 0.1 * m.crest).fract()
zinc = ramp(irid, [(0, "#d8b768"), (0.35, "#e2c987"), (0.55, "#d1a884"), (0.7, "#b9c094"), (1, "#d8b768")])
on   = m.height.threshold(0.05)
low  = (0.5 - m.crest) * grease * 1.4
material(relief=0.085, tile_size=0.08, base=surface(albedo=mix("#2b2620", mix(zinc * (0.85 + 0.25 * fine), "#5c4c34", (low * soft * 1.6).clamp()), on), metallic=on, roughness=0.24 + 0.12 * fine + 0.2 * low.clamp(), height=m.height))
