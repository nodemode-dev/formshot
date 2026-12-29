# Plant stem, cross section, 4 mm across: a stained slice under the microscope: rings of wood vessels, fibres in red, round pith cells in blue-green
stain = 0.7        # strength of the stains
depth = 0.5        # how deep it is, from flat to strong
@pixel(units=30, out="d who zone lum")
def slice_of(x, y):
    d0, w0 = cells(x, y, 1.15, 6021)
    zone, near, lum = 0, 9, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x / 10) + m - 1, floor(y / 10) + n - 1
            a, b = (i + 3) % 3, (j + 3) % 3
            cx, cy = 10 * (i + 0.35 + 0.3 * rnd(a, b, 6023)), 10 * (j + 0.35 + 0.3 * rnd(a, b, 6024))
            t = 6.2832 * rnd(a, b, 6025)
            u, v = (x - cx) * cos(t) + (y - cy) * sin(t), (y - cy) * cos(t) - (x - cx) * sin(t)
            r = hypot(u / 3.9, v / 2.6)
            if r < near:
                near = r
                zone = 0
                if r < 1.0:
                    zone = 1
                if r < 0.8:
                    zone = 2 if u < 1.4 else 3
                for k in range(4):
                    ou, ov = -1.5 + 0.0 * k + 1.35 * floor(k / 2), 0.95 * (2 * (k % 2) - 1)
                    rv = hypot(u - ou - 0.4, v - ov) / (0.82 - 0.12 * floor(k / 2))
                    if rv < 1:
                        zone, lum = 4, rv
    return d0, w0, zone, lum
f    = slice_of()
sm   = worley(scale=78, jitter=0.8, bend=0.1, seed=6031)
gran = fbm(freq=60, octaves=4, gain=0.7, seed=6032)
soft = fbm(freq=4, octaves=5, seed=6033)
z    = f.zone
pith = (0.5 - z).smoothstep(0, 0.1)
scl  = z.smoothstep(0.5, 0.6) * (1.5 - z).smoothstep(0, 0.1)
xyl  = z.smoothstep(1.5, 1.6) * (2.5 - z).smoothstep(0, 0.1)
phl  = z.smoothstep(2.5, 2.6) * (3.5 - z).smoothstep(0, 0.1)
ves  = z.smoothstep(3.5, 3.6)
w1   = (0.13 - f.d).smoothstep(0, 0.08)
w2   = (0.2 - sm.border).smoothstep(0, 0.14)
rim  = f.lum.smoothstep(0.78, 0.86) * ves
c_p  = mix(mix("#dbe6df", "#bcd8d4", stain * f.who), mix("#7fa3a0", "#2f7f86", stain), w1)
c_s  = mix(mix("#e3bfc0", "#d98a92", stain), mix("#a86a70", "#a81f3f", stain), w2)
c_x  = mix(mix("#e6d3cc", "#e0a4a4", stain), mix("#a86a70", "#b52a48", stain), w2)
c_f  = mix(mix("#cfe0d3", "#a3cfc4", stain), mix("#6f9a90", "#1f6f70", stain), w2)
c_v  = mix("#ebe8e0", mix("#a8565f", "#a31c3c", stain), rim)
col  = (c_p * pith + c_s * scl + c_x * xyl + c_f * phl + c_v * ves) * (0.85 + 0.25 * gran)
wall = w1 * pith + w2 * (scl + xyl + phl) + rim
material(relief=0.018 * (0.5 + depth), tile_size=0.004, base=surface(albedo=col, roughness=0.26 + 0.25 * gran + 0.12 * wall, height=0.25 + 0.5 * wall + 0.08 * soft + 0.04 * gran))
