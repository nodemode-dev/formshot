# Weeping concrete, 2.4 m across: retaining wall where water comes through the joints, white lime curtains, rust threads and black algae
lime = 0.55        # how much lime has run down
algae = 0.5        # dark green and black growth
c    = cast_concrete(size=0.006, holes=0.5, tie_size=0.018, ties=[(0.5, 0.5)], repeat=(3, 2), joints=2, joint_at=0.12, crumbled=0.8, sandy=0.5, seed=1101)
@pixel(units=1, out="s1")
def ooze(x, y):
    a = min(abs(y - 0.12), abs(y - 0.62))
    return smoothstep(a, 0.006, 0.003) * smoothstep(fbm(x, y, 0.13, 3, 9, 5, 0.65), -0.15, 0.15)
src  = ooze()
st   = water_stains(source=src, surface=c.tone, length=0.42, strength=1, width=0.05, streaky=0.7, seed=1102)
st2  = water_stains(source=src, surface=c.tone, length=0.3, strength=0.9, width=0.025, streaky=0.9, seed=1103)
rag  = fbm(freq=14, octaves=8, gain=0.7, seed=1104)
white = (st.out * 1.3 + 0.5 * (rag - 0.5) - 0.62 + 0.75 * lime).smoothstep(0, 0.25) * st.out.smoothstep(0.02, 0.15)
black = (st2.out + 0.7 * (fbm(freq=5, octaves=9, gain=0.68, seed=1105) - 0.5) - 0.42 + 0.6 * algae).smoothstep(0, 0.3) * st2.out.smoothstep(0, 0.2)
rust = trickle(c.ties, length=0.16, width=0.006, chance=1, seed=1106).out
d    = fine_detail(size=0.025, specks=0.4, pits=0.4, seed=1107)
soft = fbm(freq=4, octaves=9, gain=0.66, seed=1108)
wall = mix("#8b8881", "#a5a198", soft.levels(0.3, 0.7)) * (0.55 + 0.9 * d.tone)
wall = wall * (0.45 + 1.1 * c.tone)
wall = mix(wall, mix("#2f3029", "#4b5138", rag), 0.8 * black)
wall = mix(wall, mix("#c9c4b7", "#ebe8df", rag), 0.92 * white)
wall = mix(wall, "#8a4b26", 0.75 * rust)
wall = mix(wall, "#37322b", 0.85 * c.holes)
material(relief=0.012, tile_size=2.4, base=surface(albedo=wall, roughness=mix(0.9, 0.6, white * 0.6), height=c.height + 0.35 * white * (0.4 + rag) + 0.05 * d.height))
