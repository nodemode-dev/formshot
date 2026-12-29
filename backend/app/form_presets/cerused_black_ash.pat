# Cerused black ash, 50 cm across: open cathedral grain filled with white wax on ebonised wood, sharp as a woodcut
white = 0.7  # how much white sits in the pores
@pixel(units=2, out="line tick")
def crown(x, y):
    x, y = (x + 0.3) % 2, (y + 0) % 2
    i = floor(x)
    u = x - i - 0.5
    a = u + 0.05 * noise(x, y, 0.5, 1.5, 11 + i)
    r = hypot(a * 3.2, 0.7 + 0.6 * noise(x, y, 9, 1.4, 13 + i) + 0.25 * sin(3.14159 * y + 2 * i)) * 10
    f = r - floor(r)
    band = smoothstep(f, 0.0, 0.1) * smoothstep(f, 0.62, 0.2)
    return band, i
c    = crown()
pore = scratches(count=5000, length=(0.01, 0.045), width=0.0016, angle=90, angle_spread=4, depth=(0.5, 1), seed=5062)
pore2 = scratches(count=5000, length=(0.008, 0.03), width=0.0012, angle=90, angle_spread=4, depth=(0.5, 1), seed=1092)
fib  = aniso_noise(scale=(260, 7), octaves=4, gain=0.75, seed=602)
rag  = aniso_noise(scale=(200, 14), octaves=3, gain=0.7, seed=6471)
wax  = max((c.line * (0.35 + 1.1 * rag) - 0.3).smoothstep(0, 0.35), max(pore, pore2) * (0.25 + 0.75 * c.line)) * white * 1.25
dark = mix("#1f1d1c", "#3d3936", fib)
material(relief=0.001, tile_size=0.5, base=surface(albedo=mix(dark, mix("#cfcabe", "#e6e2d8", fib), wax.clamp()), roughness=0.4 + 0.25 * wax.clamp(), height=0.6 + 0.08 * fib - 0.14 * c.line - 0.12 * max(pore, pore2) + 0.08 * wax.clamp()))
