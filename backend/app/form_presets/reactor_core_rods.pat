# Reactor core, 2 m across: square lattice of capped rods seen from above, blue light in the water between, some channels open, numbered collars
glow = 0.6         # blue glow
open_ = 0.3        # empty channels
@pixel(units=8, out="z cap out_ glo id")
def core(x, y):
    i, j = floor(x), floor(y)
    a, b = i % 8, j % 8
    px, py = x - i - 0.5, y - j - 0.5
    r, t = hypot(px, py), atan2(py, px)
    k = rnd(a, b, 1231)
    q = box(px, py, 0.455, 0.455, 0.12)
    z = 0.05
    fr = smoothstep(q, 0.02, -0.02)
    z += 0.45 * fr
    if k < open_:
        z -= 0.5 * smoothstep(r, 0.3, 0.28)
        return z, 0, fr * (r > 0.3), max(1 - fr, smoothstep(r, 0.3, 0.27)), 1 + a + 8 * b
    lf = 0.12 * floor(3 * rnd(a, b, 1232))
    z += (0.22 + lf) * smoothstep(r, 0.33, 0.3)
    z -= 0.14 * smoothstep(r, 0.2, 0.18) - 0.12 * smoothstep(r, 0.1, 0.07)
    s = t / 6.2832 * 6
    f = abs(s - floor(s) - 0.5) * 1.0472 * r
    z -= 0.14 * smoothstep(f, 0.035, 0.025) * (r > 0.2) * (r < 0.34)
    dt = smoothstep(hypot(abs(px) - 0.33, abs(py) - 0.33), 0.04, 0.03)
    return z + 0.05 * dt, smoothstep(r, 0.33, 0.31), fr, 1 - fr, 1 + a + 8 * b
s    = core()
r    = tile_random(s.id, seed=1233).value
fine = fbm(freq=60, octaves=4, gain=0.8, seed=1234)
soft = fbm(freq=6, octaves=6, gain=0.6, seed=1235)
capc = ramp(r, [(0, "#b8bcc0"), (0.55, "#c8a050"), (0.75, "#9aa2ac"), (0.92, "#b86a50")], interpolation="constant")
met  = mix("#8d949a", capc, s.cap) * (0.86 + 0.24 * fine)
m    = (1 - s.glo).threshold(0.5)
halo = s.glo.blur(0.02)
material(relief=0.07, tile_size=2.0, base=surface(albedo=mix("#2a5a8c", met, m), roughness=mix(0.08, 0.3 + 0.2 * fine, m), height=s.z + 0.01 * fine, metallic=m, emissive=("#2f8cff" * s.glo * (0.2 + 1.1 * soft.smoothstep(0.3, 0.7)) * 1.9 + "#2f7cff" * halo * 0.25) * glow * 1.4))
