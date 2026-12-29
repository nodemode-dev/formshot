# Purpleheart, 50 cm across: violet timber with interlocked grain, ribbons that shine by turns as the light moves
sheen = 0.6  # contrast of the ribbons
brown = 0.2  # browned by age
@pixel(units=1, out="ribbon hair")
def rib(x, y):
    q = x * 9 + 0.35 * noise(x, y, 0.3, 0.8, 91) + 0.12 * fbm(x, y, 0.05, 0.25, 92, 4)
    n = floor(q)
    k = q - n
    s = 1
    if n % 2 > 0.5:
        s = -1
    t = 0.5 + 0.5 * s * sin(3.14159 * k)
    return t, 0.5 + 0.5 * fbm(x + s * 0.05 * (y * 0 + sin(y * 6.28319)), y, 0.009, 0.12, 93 + n % 9, 4, 0.75)
f    = rib()
pore = scratches(count=4200, length=(0.004, 0.018), width=0.0008, angle=90, angle_spread=14, seed=595)
soft = fbm(freq=3, octaves=6, gain=0.6, seed=5789)
t    = (0.35 + 0.35 * f.hair + sheen * 0.6 * (f.ribbon - 0.4) + 0.2 * (soft - 0.5)).clamp()
wood = ramp(t, [(0, "#3a1631"), (0.35, "#5f2850"), (0.7, "#8c4579"), (1, "#b0699b")])
wood = mix(mix(wood, "#6b3d33", brown * soft.smoothstep(0.3, 0.7)), "#2a1024", pore * 0.5)
material(relief=0.0005, tile_size=0.5, base=surface(albedo=wood, roughness=0.2 + 0.16 * (1 - f.ribbon) + 0.05 * f.hair, height=0.5 + 0.12 * f.hair + 0.1 * f.ribbon - 0.1 * pore))
