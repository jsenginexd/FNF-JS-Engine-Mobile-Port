# Mobile optimization pack

This file records the performance techniques being ported or evaluated for the
Haxe/Flixel mobile engine. The reference engine is a separate C++/raylib
implementation, so its algorithms are translated at the design level rather
than copied as incompatible C++.

## Visual quality (implemented)

1. **Original pixel-stage art restored**: the three `pixelUI/noteskins` sheets are back to their original 68x85 dimensions; the 40x25 downscaled replacements are removed.
2. **Regular-stage note atlas**: normal mobile stages keep the original 5470x238 Sparrow atlas at full source resolution. `NOTE_TEXTURE_QUALITY` stays at `1.0`; note textures and Sparrow XML coordinates are not downsampled or rewritten.
3. **Display-size preservation**: regular notes retain their intended on-screen size while using the untouched full-resolution atlas. Pixel stages retain their original 17x17 source cells and scaling.
4. **No note/frame reduction**: chart notes, sustain segments, receptor frames, and gameplay animation frames remain intact.

## Runtime optimizations already present on the mobile branch

4. **Compact live-note lists**: update only active chart notes rather than
   repeatedly traversing dead pooled group members.
5. **O(1) pool bookkeeping**: maintain free-note pools and active-list indices
   so dense spawn/cleanup bursts do not repeatedly scan whole groups.
6. **Cached chart fields**: read raw time, lane, sustain length, and note type
   once during chart generation instead of resolving them repeatedly.
7. **Monotonic event cursors**: advance event indices instead of shifting arrays
   or rescanning already-processed events.
8. **Reusable lane buckets**: reuse per-lane arrays for ordering work and avoid
   per-frame temporary allocations.
9. **Lua dispatch guards**: skip callback dispatch entirely when no Lua scripts
   are loaded; preserve script-aware fallback behavior.
10. **HUD dirty checks**: update text, colour, and positions only when values
    actually change.
11. **Sustain state caches**: cache animation and clipping state while the
    underlying frame/geometry remains unchanged.
12. **Hitbox invalidation**: rebuild sustain hitboxes only after scale or frame
    dimensions change.
13. **Safe note cleanup**: reset active-list indices when notes leave a group or
    are recycled, preventing stale references.

## Additional techniques adapted from the reference engine

14. **Parse hot fields once**: chart parsing should extract time/lane/type/
    sustain data into compact records, then avoid repeated dynamic reflection.
15. **Bounded read-ahead**: for very large chart files, overlap file reads and
    parsing with a bounded queue so memory use cannot grow without limit.
16. **Streaming large charts**: reserve full DOM parsing for small files; use a
    streaming parser for large charts only after compatibility tests cover
    events, custom fields, alternate chart formats, and Lua/modchart metadata.
17. **Monotonic spawn cursors**: keep the next-note index moving forward as song
    time advances; never search the full unspawned list every frame.
18. **Cached raster variants**: cache rendered note images by direction, pixel
    size, skin/theme generation, and filtering mode. Invalidate only when one
    of those keys changes.
19. **Span/dirty-region rendering**: upload only changed texture rows/columns
    when a renderer backend supports partial texture updates.
20. **Frame-work budgeting**: spread non-critical preparation (skin baking,
    cache warmup, expensive preview work) across frames; never defer hit
    detection, input, or note timing.
21. **Adaptive frame pacing**: measure actual frame work and display interval
    before changing scheduling margins. Do not guess refresh rate or insert
    sleeps into the gameplay update loop.
22. **Android performance hints**: optionally report measured frame work through
    the Android Performance Hint API when available, with runtime symbol checks
    and a safe fallback on older Android versions.
23. **SIMD only behind parity tests**: vectorized paths must compare against a
    scalar reference on randomized inputs before being enabled.
24. **Cache invalidation by generation**: theme/skin changes should increment a
    generation key so cached graphics cannot display stale assets.
25. **No unsafe parallel gameplay mutation**: worker threads may read/parse
    immutable chart data, but Flixel sprites, groups, hit state, and Lua callbacks
    remain on the main thread unless the engine explicitly guarantees otherwise.

## Safety and correctness gates

- Preserve every note, sustain segment, and animation frame.
- Preserve stable ordering for simultaneous notes and hit-priority rules.
- Keep Lua/modchart compatibility; use the full compatibility path when scripts
  can inspect or mutate note objects.
- Do not claim an FPS gain without a repeatable before/after benchmark on the
  same chart, settings, device, and thermal state.
- Treat visual filtering and gameplay simulation as separate systems.
- Any streaming parser must round-trip representative Psych, legacy, and
  custom chart data before it replaces the current loader.

## Next measured targets

- Profile BotPlay CPU time by phase: note update, sustain clipping, sorting,
  group traversal, Lua dispatch, and rendering submission.
- Profile GPU time separately from CPU time; antialiasing may improve edges but
  can slightly increase texture sampling cost.
- Benchmark dense charts at fixed scroll speed and fixed camera zoom.
- Verify sustain seams at multiple zoom levels and both scroll directions.


## HXCPP native C++ kernels (implemented, benchmark pending)

26. **Native note-distance kernel**: primitive-only HXCPP C++ implementation for
    the per-note scroll-distance calculation, with an equivalent Haxe fallback
    for non-C++ targets.
27. **Native sustain-scale kernel**: primitive-only HXCPP C++ implementation
    for sustain scale calculation, including pixel-stage and end-cap cases.
28. **No object marshalling**: these kernels accept only scalar values, avoiding
    conversion of Haxe arrays or sprite objects across the native boundary.

These kernels prove the native integration path and preserve the same formulas.
They are not yet evidence of a measurable speedup: HXCPP already compiles Haxe
to C++, so the next step is profiling and comparing generated native code. Larger
wins are expected only from reducing allocations, traversals, and memory traffic,
not merely rewriting arithmetic in C++.

## Latest measured-risk reductions (build validation pending)

29. **Per-sustain scale cache**: calculate a sustain's vertical scale only when
    BPM step duration, song speed, note speed multiplier, note skin scale,
    pixel-stage mode, pixel zoom, or end-cap state changes. This avoids repeating
    the same native math call for every unchanged sustain on every frame.
30. **Allocation-free rating-rank selection**: replace the temporary ten-item
    Boolean array in rating recalculation with ordered comparisons while keeping
    the exact original priority and fcStrings indexes.
31. **Reusable combo digit storage**: clear the existing combo-digit array rather
    than allocate a new array for every popup.
32. **Seek cleanup consistency**: unregister notes from the compact active-note
    lists before removing them from Flixel groups; clear the group-membership flag
    and guard null group entries to avoid stale references after seeking.

These changes preserve the original note timing, note count, visual frames,
combo ranking precedence, and chart ordering. Confirm the Android build and test
seek/restart, all sustain types, BPM changes, both scroll directions, and dense
BotPlay charts before claiming a device-side FPS gain.

33. **Adaptive stable chart merge**: leave fully sorted charts untouched; merge a
    small number of already-sorted time ranges in linear passes, preserving the
    relative order of equal-time notes. Fall back to the existing general sort
    when there are many disordered ranges.

34. **Scale-aware mobile note sampling**: regular note atlases and receptors
    use smooth filtering and sub-pixel rendering; pixel-art notes retain nearest
    sampling and pixel-aligned rendering. The setting is applied after atlas
    reloads so animation changes cannot reset it.
35. **Cached scroll-distance factor**: each note recalculates its combined
    scroll-speed multiplier only when song speed or that note's speed multiplier
    changes. Per-frame distance updates then use one delta multiplication and
    preserve the existing upscroll/downscroll sign convention.
36. **Cached hit-window multipliers**: each note caches the early/late
    safe-zone products when timing preferences change. The original comparison
    expressions and strict boundaries remain unchanged to preserve hit accuracy.
37. **Hybrid stable lane sorting**: nearly sorted lanes keep the low-cost
    insertion path; heavily disordered lanes switch to a reusable stable merge
    buffer, avoiding quadratic worst-case sorting while preserving equal-Y order.
38. **NPS history cursors**: advance read cursors when old samples leave the
    rolling window and compact the arrays only after a large consumed prefix.
    This avoids shifting every surviving hit/date pair on each update while
    preserving the same rolling-window sums.

## 35 additional Optimization-menu quick-access controls

The Optimization menu now includes 35 more controls backed by existing
`ClientPrefs` settings and runtime handlers. These are centralized shortcuts
to settings that were previously spread across Graphics and Visuals menus; they
are not 35 newly invented algorithms or a claim of 35 independent FPS gains.

They cover stage quality, global antialiasing, general shaders, motion blur,
GPU texture caching, dynamic spawn-window behavior, player/opponent splashes,
note RGB coloring, simple popups, HUD/NPS/combo displays, miss ratings, health
bar smoothing, flashing, camera/score zooms, FPS/RAM overlays, Botplay text,
combo stacking, menu tips, Discord presence, startup update checks, rainbow FPS,
render-time GC behavior, GO taunts, hitbox hints, mobile vibration, the Botplay
watermark, legacy sustain presentation, and the render-profiling overlay.

None of these controls changes the chart's note count, sustain-piece count,
note atlas resolution, receptor frames, or note animation-frame count. Some
controls intentionally trade optional effects or overlays for less work; the
descriptions in the menu explain the individual trade-offs.

## 20 new engine-level Optimization controls

Unlike the 35 quick-access settings above, these 20 switches were added
specifically for new runtime code paths. Each has its own persisted
`ClientPrefs` flag and can be enabled or disabled independently:

1. **Cache BPM Time Queries**: memoizes repeated time-to-BPM lookups for an
   unchanged BPM map and unchanged base tempo.
2. **Cache BPM Step Queries**: memoizes repeated step-to-BPM lookups with the
   same invalidation rules.
3. **Cache Step Conversions**: caches exact repeated `getStep()` queries.
4. **Cache Rounded Step Conversions**: caches exact repeated
   `getStepRounded()` queries without changing its rounding expression.
5. **Indexed Quant BPM Lookup**: uses Conductor's active BPM cursor instead of
   scanning the full BPM-change array for quant colors.
6. **Cache Quant Color Buckets**: reuses quant classification for notes sharing
   the exact timestamp and timing-map inputs.
7. **Cache Rainbow Note Colors**: retains the computed hue and dark color until
   the note time or rainbow period changes.
8. **Skip Unchanged Note RGB Writes**: avoids writing identical note RGB shader
   values.
9. **Skip Static Receptor Updates**: skips animation traversal only for a
   one-frame static receptor with no pending reset.
10. **Skip Duplicate Receptor Plays**: skips duplicate one-frame receptor animations only; multi-frame press/confirm
    animations remain restartable.
11. **Cache Receptor Alignment**: skips offset/origin recalculation while the
    active receptor animation frame is unchanged; atlas reload invalidates it.
12. **Cache Spawn Window Math**: recalculates the spawn lead window only when
    its speed or preference inputs change.
13. **Cache NPS Window Math**: reuses the NPS window multiplication until its
    multiplier changes.
14. **Cache Bot Energy HUD**: reuses unchanged Bot Energy HUD values and
    bypasses the cache when Lua scripts are loaded.
15. **Skip Unchanged Icon Frame Writes**: avoids reassigning an already-correct
    health-icon frame.
16. **Skip Unchanged Icon Hitbox Updates**: avoids refreshing icon hitboxes
    when their scales have not changed.
17. **Skip Unchanged Icon Position Writes**: avoids writing identical health
    icon coordinates.
18. **Cache Camera Damping Factor**: computes the same damping factor once and
    reuses it for both camera layers.
19. **Skip Unchanged Score Text Writes**: avoids assigning the score text when
    the generated line is identical.
20. **Cache Motion Blur Uniform Writes**: avoids rewriting unchanged motion
    direction and radius uniform values on the CPU.

All 20 default to enabled on mobile and disabled on non-mobile builds. They do
not reduce the chart note count, NPS capacity, sustain segments, source texture
resolution, receptor-frame count, or note animation-frame count. These are
targeted CPU/property-write reductions, not a guaranteed FPS percentage; actual
gains depend on the chart, scripts, and device workload.

## Nine active gameplay optimization controls

The Optimization menu exposes nine active switches for note hot paths:

- **Fast Mobile Note Updates**: uses compact active-note arrays rather than Flixel's generic group update traversal on mobile. Disabling it restores the normal group update path; it does not remove notes or alter timing.
- **Adaptive Note Sorting**: keeps the 1/4/8-frame large-chart sort cadence. Disabling it forces a sort interval of one frame.
- **Cache Sustain Scale**: reuses sustain scale calculations until an input changes.
- **Cache Sustain Clipping**: skips repeated frame clipping while the frame and clip rectangle are unchanged.
- **Cache Note Hit Windows**: reuses early/late hit-window products while timing preferences remain unchanged.
- **Cache Note Distance**: reuses the note travel multiplier until song speed or that note's speed multiplier changes.
- **Cache Note Transforms**: avoids writing unchanged note coordinates while preserving motion whenever the target position changes.
- **Cache Sustain Hitbox**: skips rebuilding unchanged sustain hitboxes.
- **Batched Botplay Skips**: uses the callback-safe batch path only for supported ordinary overdue notes; special-note and Lua paths keep their compatibility behavior.

These nine switches default to enabled on mobile. The experimental indexed render-loop setting is intentionally disabled: note groups keep Flixel's native draw path until the custom path passes device-side visibility and camera-routing tests. The regular note atlas remains full resolution (NOTE_TEXTURE_QUALITY = 1.0), and Smooth Note Textures remains enabled by default for regular, non-pixel-art notes and receptors. These controls do not remove chart notes, sustain pieces, or animation frames.


## Threadripper-inspired mobile adaptation (implemented, Android build pending)

39. **Binary-search seek cursors**: `PlayState.loopCallback` now positions the unspawned-note and event cursors with upper-bound binary searches. The search returns the first entry whose timestamp is strictly greater than the seek target, preserving the old `<= startingPoint` behavior for every note/event at the exact seek time. This changes cursor positioning from O(n) scans to O(log n) without changing note data, chart ordering, hit logic, rendering, or Lua callbacks.

The reference's block-index search is adapted as a small, platform-neutral Haxe change. It does not import Threadripper's native C++/raylib renderer or thread model. Android validation should cover seeks at 0 ms, before the first note, exactly on a timestamp shared by multiple notes/events, between entries, and after the final entry; then verify normal playback and loop/restart behavior. No FPS or load-time gain is claimed from this seek-only change.


## Mathematical performance lab

The detailed workload equations, Amdahl analysis, cache-locality model, bounded-queue stability condition, benchmark matrix, and correctness/property-test plan are maintained in [MATHEMATICAL_PERFORMANCE_LAB.md](MATHEMATICAL_PERFORMANCE_LAB.md). This is an analysis and validation plan; it does not claim an FPS gain before repeatable Android measurements.
