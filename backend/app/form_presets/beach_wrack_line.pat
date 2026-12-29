# Beach wrack line, 2.4 m across: curved tide lines of dark torn weed, sticks, shells and cork left on pale sand
heap = 0.55        # how much the tide has left
wob  = fbm(freq=2, octaves=4, gain=0.5, seed=121)
arc  = warp(waves(shape="triangle", freq=(0, 2)), amount=0.13, freq=2, octaves=4, seed=122)
band = (arc - 0.86 + 0.2 * (wob - 0.5)).smoothstep(0, 0.1)
thin = warp(waves(shape="triangle", freq=(1, 3), phase=0.3), amount=0.1, freq=3, octaves=4, seed=123).smoothstep(0.94, 0.99) * 0.6
den  = max(band, thin * 0.5) * (0.4 + heap)
w    = debris(density=den.clamp(), size=0.075, smallest=0.006, wide=0.09, amount=1.6, small=0.9, split=0.6, chips=0.35, bend=1, torn=1.2, patchy=0.2, seed=124)
st   = debris(density=(den * 0.5 + 0.02).clamp(), size=0.12, smallest=0.03, wide=0.06, amount=0.35, small=0.2, split=0.1, chips=0.1, bend=0.4, seed=125)
sh   = scatter(density=(den + 0.06).clamp(), count=420, shape="chip", size=0.011, scale=(0.3, 1), seed=126)
r, q = tile_random(w.id, seed=127).value, tile_random(sh.id, seed=128).value
sand = fbm(freq=128, octaves=5, gain=1.0, seed=129)
soft = fbm(freq=4, octaves=6, gain=0.58, seed=130)
bed  = mix("#c7b08a", "#ab946f", arc.smoothstep(0.6, 0.95) * 0.6 + 0.4 * soft) * (0.68 + 0.55 * sand)
weed = ramp(r, ["#2f2a22", "#46391f", "#564427", "#33331f"]) * (0.7 + 0.6 * w.grain)
s1   = sh.height.smoothstep(0.1, 0.3)
col  = mix(mix(bed, weed, w.cover), mix("#a08d76", "#cbbba4", st.grain), st.cover)
col  = mix(col, ramp(q, ["#efe9dc", "#d8b9a0", "#8f8f98", "#e4d3b2"]), s1)
h    = 0.25 * soft + 0.02 * sand + w.cover * (0.05 + 0.3 * w.height)
material(relief=0.035, tile_size=2.4, base=surface(albedo=col, roughness=0.9 - 0.45 * w.cover * (1 - st.cover), height=max(max(h, st.cover * (0.3 + 0.45 * st.height)), s1 * (0.32 + 0.25 * sh.height))))
