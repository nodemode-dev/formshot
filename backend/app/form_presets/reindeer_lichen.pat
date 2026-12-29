# Reindeer lichen, 25 cm across: pale silver-green cushions like sponge, twigs forking into ever finer twigs until they are lace

sulphur = 0.3      # yellow-green in the grey
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=6, out="h id tip")
def lace(x, y):
    best, me, ti = 0, 0, 0
    for lay in range(4):
        z0 = 0.18 + 0.2 * lay
        sc = 0.62 - 0.08 * lay
        ox, oy = x + 0.13 * noise(x, y, 0.5, 0.5, 4151 + lay) + 0.31 * lay, y + 0.13 * noise(x, y, 0.5, 0.5, 4161 + lay) + 0.17 * lay
        d1, w1 = cells(ox, oy, sc, 4171 + 3 * lay)
        cush = noise(x, y, 2.2, 2.2, 4181) * 0.22
        thick = 0.045 + 0.02 * noise(x, y, 0.3, 0.3, 4183)
        gap = smoothstep(noise(x, y, 0.8, 0.8, 4185 + lay), -0.35, -0.1) if lay > 1 else 1
        e = thick * gap - d1
        if e > 0:
            z = z0 + cush + 0.12 * sqrt(clamp(e / thick, 0, 1))
            if z > best:
                best, me, ti = z, 1 + lay + 4 * floor(w1 * 50), lay / 3
    return best, me, ti
f    = lace()
fine = worley(scale=70, bend=0.6, seed=4191)
r    = tile_random(f.id, seed=4192).value
soft = fbm(freq=3, octaves=5, seed=4193)
d    = fine_detail(size=0.03, specks=0.4, pits=0.3, seed=4194)
on   = f.h.smoothstep(0.03, 0.12)
tone = (f.h + 0.1).clamp()
col  = mix(mix("#a9b3a0", "#dfe3d3", 0.5 * r + 0.5 * f.tip), "#c9cf8a", (soft * 1.4 - 0.7 + sulphur).clamp()) * (0.3 + 0.75 * tone) * (0.72 + 0.45 * d.tone)
material(relief=0.09 * (0.5 + depth), tile_size=0.25, base=surface(albedo=mix("#39382a", col, on), roughness=0.85, height=f.h + 0.08 * (0.15 - fine.border).smoothstep(0, 0.15)), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
