# Atlas moth wing, 12 cm across: velvet russet with zigzag lines in white and black, clear triangular windows, dusty pink bands
dust = 0.5         # scale dust over the bands
@pixel(units=1, out="zone zig win rim")
def panel(x, y):
    v = y + 0.05 * sin(6.2832 * x) + 0.006 * noise(x, y, 0.05, 0.05, 1951)
    v = v - floor(v)
    s = abs(x * 11 - floor(x * 11) - 0.5) * 2
    z = v - 0.028 * s
    zig = smoothstep(abs(z - 0.22), 0.007, 0.003) + smoothstep(abs(z - 0.72), 0.007, 0.003)
    k = floor(x * 4) % 4
    p = x * 4 - floor(x * 4) - 0.5
    q = (0.62 - 0.07 * (k % 2) - v) / (0.2 - 0.07 * (k % 2))
    tri = min(min(q, 1 - q) * 0.2 * 3, ((0.21 - 0.07 * (k % 2)) * q ** 0.7 - abs(p + 0.12 * (1 - q))) * 0.7)
    return z, min(zig, 1), smoothstep(tri, 0.0, 0.012), smoothstep(tri, -0.05, -0.035) * smoothstep(tri, 0.004, -0.004)
w    = panel()
scl  = fbm(freq=110, octaves=4, gain=0.95, seed=1961)
soft = fbm(freq=4, octaves=5, gain=0.55, seed=1962)
hue  = ramp(w.zone, [(0, "#8f6a4a"), (0.14, "#6b4432"), (0.2, "#42302b"), (0.235, "#d9b8ae"), (0.3, "#b88a78"), (0.42, "#8a5540"), (0.62, "#7a4a38"), (0.705, "#46302a"), (0.735, "#e0c6bc"), (0.83, "#b59a7c"), (0.93, "#c4a468"), (1, "#8f6a4a")])
col  = mix(hue, "#efe6da", w.zig * 0.9)
col  = mix(col, "#2a201d", w.rim * 0.9)
glass = mix("#c9bfae", "#e6dfd0", soft)
col  = mix(col * (0.62 + dust * scl + 0.2 * soft), glass, w.win)
material(relief=0.006, tile_size=0.12, base=surface(albedo=col, roughness=mix(0.88, 0.25, w.win), height=0.45 * scl * (1 - w.win) + 0.25 * w.rim + 0.15 * soft))
