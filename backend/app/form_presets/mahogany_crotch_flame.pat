# Crotch mahogany, 80 cm across: a feather plume rising from the fork of the tree, mirrored about a dark spine
plume = 0.6  # brightness of the feather
@pixel(units=1, out="barb spine strand")
def feather(x, y):
    s = x - 0.5 + (0.02 * sin(y * 6.28319) + 0.012 * noise(x, y, 0.15, 0.15, 52)) * sin(3.14159 * x)
    u = abs(s)
    v = y + 0.42 * pow(u + 0.0001, 0.62) + 0.02 * fbm(x, y, 0.12, 0.12, 51, 4)
    w = v - floor(v)
    barb = fbm(u * 0.35 + 0.3, w, 0.09, 0.05, 53, 5, 0.65) + 0.5 * fbm(u * 0.2, w, 0.2, 0.02, 54, 4, 0.7)
    return clamp(0.5 + 0.75 * barb * (1 - 0.4 * smoothstep(u, 0.3, 0.5)), 0, 1), smoothstep(u, 0.055, 0.0), 0.5 + 0.5 * fbm(u * 0.3, w, 0.3, 0.008, 55, 4, 0.8)
f    = feather()
pore = scratches(count=3500, length=(0.004, 0.02), width=0.0008, angle=90, angle_spread=60, seed=3551)
t    = (0.62 * f.barb + 0.38 * f.strand)
wood = ramp((0.5 + (t - 0.5) * (0.8 + 1.3 * plume)).clamp(), [(0, "#3e150d"), (0.35, "#6f2a18"), (0.65, "#a34d2b"), (1, "#d18a55")])
wood = mix(wood, "#331009", (0.6 * f.spine * (0.4 + f.strand) + 0.4 * pore).clamp())
material(relief=0.0006, tile_size=0.8, base=surface(albedo=wood, roughness=0.12 + 0.1 * (1 - t), height=0.5 + 0.2 * f.barb + 0.06 * f.strand - 0.1 * pore))
