# Leopardskin rhyolite, 20 cm across: tan and rose volcanic stone with broken dark rings round pale spots, like a leopard coat

rings_ = 0.6       # how closed the dark rings are
@pixel(units=7, out="z id")
def spot(x, y):
    best, who = 9, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 14) % 7, (j + 14) % 7
            me = 1 + u + 7 * v
            px, py = x - i - 0.5 - 0.8 * (rnd(u, v, 704) - 0.5), y - j - 0.5 - 0.8 * (rnd(u, v, 705) - 0.5)
            an = 6.2832 * rnd(u, v, 706)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            z = (hypot(qx, qy * (1 + 0.5 * rnd(u, v, 701))) + 0.09 * fbm(x, y, 0.4, 0.4, 702, 4)) / (0.16 + 0.34 * rnd(u, v, 703))
            if z < best:
                best, who = z, me
    return best, who
s = spot()
own = tile_random(s.id, seed=708).value
broken = fbm(freq=16, octaves=5, gain=0.6, seed=709)
cloud = fbm(freq=5, octaves=7, gain=0.62, seed=710)
ring = (1 - abs(s.z - 0.98) * 5).clamp().smoothstep(0, 0.4) * (rings_ + 0.55 - broken * 1.1).smoothstep(0, 0.1)
in_ = (1 - s.z).smoothstep(0, 0.1)
eye = (0.42 - s.z).smoothstep(0, 0.1) * (own > 0.5)
halo = (1.6 - s.z).smoothstep(0, 0.5)
d = fine_detail(size=0.02, specks=0.5, pits=0.08, seed=711)
bed = mix(mix("#a8795f", "#c49a78", cloud), "#8b5548", 0.6 * (1 - halo))
body = mix("#e0c7a2", "#cfa98a", own)
stone = mix(mix(bed, body, in_), "#8d6248", 0.7 * eye)
stone = mix(stone, "#3d2723", 0.92 * ring) * (0.64 + 0.72 * d.tone)
material(relief=0.0006, tile_size=0.2, base=surface(albedo=stone, roughness=0.13 + 0.12 * d.tone, height=0.5 + 0.1 * d.height))
