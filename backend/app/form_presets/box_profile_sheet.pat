# Box-profile steel sheet, 1 m across: deep square-shouldered ribs with two small stiffeners in every pan, plastic-coated grey, screws with washers
grime = 0.4        # streaks below the screws
@pixel(units=3, out="height screw wash side")
def form(x, y):
    a = abs(x - floor(x) - 0.5)
    z = smoothstep(a, 0.17, 0.11)
    z += 0.1 * smoothstep(abs(a - 0.36), 0.035, 0.012)
    dy = y - round(y / 1.5) * 1.5 + 0.0
    p, q = (x - round(x)), dy - 0.4
    r = hypot(p, q)
    hx = max(abs(p), abs(p) * 0.5 + abs(q) * 0.866)
    w = smoothstep(r, 0.05, 0.044)
    s = smoothstep(hx, 0.03, 0.026)
    return z + 0.09 * w + 0.13 * s, s, w, smoothstep(abs(a - 0.14), 0.05, 0.0)
m    = form()
d    = fine_detail(size=0.02, specks=0.25, pits=0.15, seed=818)
soft = fbm(freq=4, octaves=8, gain=0.67, seed=825)
run  = trickle(m.wash, length=0.35, spacing=0.004, chance=0.7, width=0.007, seed=832)
rain = aniso_noise(scale=(60, 3), octaves=4, gain=0.68, seed=839)
dirt = max(run.out, (rain * soft * 2.4 - 0.5).clamp() * 0.6) * grime
on   = m.wash.threshold(0.5)
material(relief=0.045, tile_size=1, base=surface(albedo=mix(mix(mix("#59636b", "#75808a", 0.4 * d.tone + 0.6 * soft), "#3f3a33", dirt), "#b9bdc0", on), metallic=on, roughness=0.38 + 0.14 * d.tone + 0.3 * dirt, height=m.height + 0.008 * d.height))
