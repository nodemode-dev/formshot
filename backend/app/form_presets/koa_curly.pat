# Curly koa, 45 cm across: golden brown Hawaiian wood, oblique waves of light crossing chocolate growth streaks
curl  = 0.6  # strength of the curl
@pixel(units=1, out="wave streak hair")
def island(x, y):
    p = 9 * y + 5 * x + 1.1 * noise(x, y, 0.25, 0.25, 791) + 0.5 * noise(x, y, 0.08, 0.12, 792)
    k = 0.5 + 0.5 * sin(p * 6.28319)
    k = k * (0.6 + 0.55 * noise(x, y, 0.12, 0.2, 793)) + 0.2
    q = x + 0.012 * sin(p * 6.28319) + 0.05 * noise(x, y, 0.4, 0.7, 794)
    return clamp(k, 0, 1), 0.5 + 0.5 * fbm(q, y, 0.12, 1.4, 795, 4, 0.6), 0.5 + 0.5 * fbm(q, y, 0.008, 0.3, 796, 4, 0.75)
f    = island()
t    = (0.45 * f.streak + 0.25 * f.hair + 0.5 * curl * f.wave).clamp()
wood = ramp(t, [(0.12, "#4a2614"), (0.32, "#8a4c22"), (0.52, "#bd7a38"), (0.75, "#e0aa62"), (1, "#efcf94")])
material(relief=0.0007, tile_size=0.45, base=surface(albedo=wood, roughness=0.24 - 0.12 * f.wave * curl + 0.05 * f.hair, height=0.45 + 0.2 * f.wave * curl + 0.05 * f.hair))
