# Face-milled steel, 25 cm across: arcs of the cutter crossing in passes, a step between two of them, coolant stains
stain = 0.3        # coolant stains
@pixel(units=4, out="arc cross id")
def mill(x, y):
    i = floor(y)
    b = y - i - 0.5
    r = 0.62
    sweep = sqrt(max(r * r - b * b, 0))
    dirn = 1 - 2 * (i % 2)
    return x * 18 - dirn * sweep * 18, x * 18 + dirn * sweep * 18, 1 + i
m    = mill()
fine = 0.5 + 0.5 * sin(m.arc * 6.2832)
back = 0.5 + 0.5 * sin(m.cross * 6.2832)
half = 0.5 + 0.5 * sin(m.arc * 6.2832 * 3)
r    = tile_random(m.id, seed=2).value
soft = fbm(freq=5, octaves=8, gain=0.68, seed=3)
hair = fbm(freq=100, octaves=3, gain=0.85, seed=4)
groove = 0.6 * fine + 0.18 * back + 0.22 * half
wet  = (soft - 0.72 + 0.3 * stain).smoothstep(0, 0.1)
material(relief=0.0016, tile_size=0.25, base=surface(albedo=mix(mix("#a5a7a8", "#d2d3d3", 0.6 * groove + 0.2 * r + 0.2 * hair), "#8f7a62", wet * 0.35), metallic=1, roughness=0.2 + 0.16 * groove + 0.2 * wet, height=0.7 * groove + 0.25 * r))
