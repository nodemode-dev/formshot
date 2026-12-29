# Elastic bandage, 12 cm across: tan crepe bandage, crinkled threads drawn into fine ridges, blue edge lines, turns laid half over each other
stretch = 0.4      # how far it is pulled out
@pixel(units=6, out="t line_ f id")
def wrap(x, y):
    s = x + 0.1 * sin(6.2832 * y / 6)
    j = floor(s)
    f = s - j
    u = f * 30
    a = u - floor(u) - 0.5
    v = y * 16 + 0.35 * noise(x, y, 0.2, 0.3, 851) + 0.5 * (floor(u) % 2)
    b = v - floor(v) - 0.5
    t = sqrt(max(1 - (a / 0.55) ** 2, 0)) * (0.35 + 0.65 * sqrt(max(1 - (b / 0.5) ** 2, 0)))
    return t, (f > 0.06 and f < 0.1), f, 1 + j
p    = wrap()
crin = aniso_noise(scale=(24, 130), octaves=3, gain=0.7, seed=522)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=75)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=130)
lip  = p.f.smoothstep(0.05, 0.0)
body = mix("#a97f5c", "#e3c09a", (0.5 * p.t + 0.3 * crin + 0.2 * fine).clamp()) * (0.92 + 0.14 * soft)
body = mix(body, "#4a76a8", p.line_ * 0.85) * (1 - 0.4 * p.f.smoothstep(0.86, 1))
material(relief=0.012, tile_size=0.12, base=surface(albedo=body, roughness=0.9, height=0.5 * (1 - p.f) + 0.25 * p.t * (1 - 0.6 * stretch) + 0.2 * crin * (1.2 - stretch) + 0.06 * lip))
