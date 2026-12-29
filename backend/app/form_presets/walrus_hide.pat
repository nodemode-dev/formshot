# Walrus hide, 70 cm across: thick cinnamon folds hanging in rolls, lumpy cobbled skin, a stubble of short hair
folds = 0.6        # depth of the rolls
@pixel(units=1, out="roll crease")
def rolls(x, y):
    v = y * 6 + 0.9 * noise(x, y, 0.5, 0.4, 703) + 0.35 * noise(x, y, 0.2, 0.2, 704)
    f = v - floor(v)
    return sqrt(sin(3.14159 * f ** 0.6)), smoothstep(min(f, 1 - f), 0.1, 0.0)
q    = rolls()
cob  = worley(scale=30, stretch=2, along="x", bend=0.5, seed=705)
lump = cob.border.smoothstep(0, 0.35)
soft = fbm(freq=4, octaves=7, gain=0.62, seed=706)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=707)
hair = scratches(count=1500, length=(0.01, 0.025), width=0.0011, angle=88, angle_spread=30, seed=708)
col  = mix("#6f4632", "#b98867", 0.4 * lump + 0.4 * soft + 0.25 * q.roll) * (0.75 + 0.4 * fine)
col  = mix(mix(col, "#4b2d22", q.crease * 0.7), "#d9b793", hair * 0.35)
material(relief=0.075, tile_size=0.7, base=surface(albedo=col, roughness=0.75, height=(0.4 + folds) * 0.7 * q.roll + 0.17 * lump + 0.12 * soft + 0.02 * hair))
