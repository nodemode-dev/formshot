# Fused glass strips, 24 cm across: cut strips of clear and coloured glass melted side by side, softened ridges, trapped lines of bubbles
fused = 0.5        # how flat they melted
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
cuts = [(0, 0.055), (0.055, 0.13), (0.13, 0.165), (0.165, 0.27), (0.27, 0.31), (0.31, 0.4), (0.4, 0.43), (0.43, 0.53), (0.53, 0.6), (0.6, 0.63), (0.63, 0.74), (0.74, 0.79), (0.79, 0.87), (0.87, 0.9), (0.9, 1.0)]
@pixel(units=1, out="bump id over")
def strips(x, y):
    b, me, o = 0, 0, 0
    xx = x + 0.004 * sin(6.2832 * y) + 0.002 * sin(12.566 * y + 2)
    xx = xx - floor(xx)
    for i, (l, r) in enumerate(cuts):
        if xx >= l and xx < r:
            e = min(xx - l, r - xx)
            me, b = i + 1, sqrt(1 - (1 - clamp(e / 0.018, 0, 1)) ** 2)
    for q in (0.18, 0.52, 0.83):
        d = y - q - 0.006 * sin(6.2832 * x + q * 9)
        w = 0.022 + 0.018 * sin(q * 20)
        o = max(o, sqrt(max(1 - (d / w) ** 2, 0)))
    return b, me, o
p    = strips()
hue  = ramp(tile_random(p.id, seed=461).value, [(0, "#1f6f9f"), (0.14, "#cfe3e2"), (0.32, "#e07b2e"), (0.45, "#3aa89a"), (0.58, "#ecc64a"), (0.7, "#c23350"), (0.82, "#e8eee9"), (0.92, "#5b3f8c")], interpolation="constant")
bub  = scatter(density=p.bump.smoothstep(0.9, 0.3), count=900, size=0.0045, scale=(0.2, 1), softness=1, seed=469)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=480)
flow = aniso_noise(scale=(60, 5), octaves=3, gain=0.6, seed=487)
on   = p.over.smoothstep(0, 0.3)
material(relief=0.014, tile_size=0.24, base=surface(albedo=(mix(mix(hue * (0.7 + 0.25 * p.bump + 0.15 * flow), "#eaf2ee", on * 0.38), "#f0f0ea", bub.height * 0.5)) * (1 - 0.4 * vary * tile_random(p.id, seed=496).value),
    roughness=0.04 + 0.05 * soft, height=((0.75 - 0.4 * fused) * p.bump + 0.3 * p.over + 0.06 * soft + 0.06 * bub.height) * (0.4 + 1.2 * depth)))
