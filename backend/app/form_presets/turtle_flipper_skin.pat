# Sea turtle flipper, 25 cm across: dark leaf-shaped plates from large to small, outlined in cream, smooth and wet
wet = 0.6          # wet shine
@pixel(units=1, out="height id e size")
def plates(x, y):
    d, who = cells(x, y, 0.1, 1401)
    q, who2 = cells(x, y, 0.045, 1402)
    lane = smoothstep(noise(x, y, 0.45, 0.45, 1403), -0.02, 0.02)
    e = d * lane + q * 1.4 * (1 - lane)
    if abs(lane - 0.5) < 0.499:
        e = min(e, 0.004)
    e += 0.0022 * fbm(x, y, 0.03, 0.03, 1404, 3)
    return smoothstep(e, 0.003, 0.018), 1 + floor(who * 5000) * (lane > 0.5) + floor(who2 * 5000) * (lane < 0.5), e, lane
s    = plates()
r    = tile_random(s.id, seed=1411).value
d    = fine_detail(id=s.id, size=0.02, specks=0.4, pits=0.1, seed=1412)
plate = mix("#37332c", "#7a5a38", 0.6 * r + 0.3 * s.size) * (0.55 + 0.9 * d.tone)
plate = mix(plate, "#a07c4a", s.e.smoothstep(0.022, 0.006) * 0.5)
seam = mix("#cbbf9f", "#e8e0c8", d.tone)
material(relief=0.012, tile_size=0.25, base=surface(albedo=mix(seam, plate, s.height.smoothstep(0.1, 0.5)), roughness=(0.62 - 0.42 * wet + 0.18 * d.tint).clamp(0.1, 1), height=0.8 * s.height + 0.05 * d.height))
