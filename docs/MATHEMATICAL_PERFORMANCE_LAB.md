# Mathematical Performance Lab

Status: analysis model and experiment plan. No FPS improvement is claimed until measurements on the target Android device confirm it.

This lab turns optimization decisions into measurable hypotheses. It is designed around the current Haxe/Flixel mobile gameplay path and the existing phase timers in `PlayState.hx`.

## 1. Hard constraints

Any optimization must preserve:

- Every chart note and sustain segment.
- Note timestamps, lane, side, type, hit windows, and simultaneous-note ordering.
- BotPlay and player hit semantics.
- Receptor, note, sustain, and animation frames.
- Lua/modchart compatibility through the existing safe fallback.
- The original visual output unless a separate visual setting is deliberately changed.

A faster result that violates one of these constraints is a regression, not an optimization.

## 2. Frame-time budget

For a target refresh rate (F), the frame budget is:

[
B(F)=\frac{1000}{F}\text{ ms}
]

Examples:

| Refresh rate | Total frame budget |
|---:|---:|
| 60 Hz | 16.667 ms |
| 90 Hz | 11.111 ms |
| 120 Hz | 8.333 ms |

The game does not get the entire budget. Android scheduling, audio, compositing, garbage collection, and other processes also consume time. Therefore, the engine should target a measured gameplay budget below (B(F)), not assume it owns the whole interval.

A frame misses its target when:

[
T_{frame}=T_{fixed}+T_{notes}+T_{sustains}+T_{sort}+T_{events}+T_{scripts}+T_{draw}+T_{GC}>B(F)
]

The first task is to measure each term under the same chart, settings, device temperature, and refresh rate.

## 3. Workload model for dense charts

Let:

- (N): total chart notes.
- (A): currently active ordinary notes.
- (S): active sustain pieces.
- (P): allocated/pool slots scanned by a generic group.
- (E): pending events.
- (L): Lua callbacks or script-visible operations in the frame.
- (I): number of inversions in a sequence being sorted.

A useful first-order CPU model is:

[
T_{CPU}\approx c_0+c_AA+c_SS+c_EE+c_LL+c_PP+T_{sort}(A+S)
]

The coefficients (c_i) are not guesses to hard-code. They are estimated from profiling runs by varying one workload dimension at a time.

### Active-list traversal

If the engine can safely iterate only active notes, the work changes from a traversal proportional to pool capacity (P) to one proportional to active count (A):

[
R_{traversal}\approx\frac{P}{A}
]

This is a count ratio, not a promised speedup. Cache misses, branches, Lua compatibility, and per-note work still matter.

### Spawn-window work

For a sorted unspawned chart, a monotonic cursor should visit each chart entry at most once during ordinary forward playback:

[
C_{spawn}(N)=O(N)
]

The key invariant is monotonicity: the cursor never moves backward except through an explicit seek/restart path. Repeatedly scanning from index zero would turn the same work into avoidable repeated traversal.

## 4. Algorithmic complexity and break-even rules

### Binary search

For a sorted array of (N) entries:

[
C_{linear}(N)=N
]

[
C_{binary}(N)=\lceil\log_2(N+1)\rceil
]

At (N=1,000,000), the binary-search bound is about 20 comparisons rather than up to one million linear comparisons. This is a comparison-count result, not a measured wall-clock speedup. It applies to seek cursor placement, not normal per-frame note updates.

### Adaptive stable sorting

Insertion sorting is attractive when the sequence is nearly sorted. Its work is approximately:

[
C_{insert}=O(N+I)
]

A stable merge sort has:

[
C_{merge}=O(N\log_2N)
]

The current hybrid path starts with insertion work and falls back after a movement threshold. The threshold should be tuned from measured distributions of (N), (I), and elapsed time. The correctness test must verify stable ordering for equal timestamps or equal Y coordinates.

### Amdahl's law

If a fraction (p) of total frame time is improved by a factor (s), the maximum whole-frame speedup is:

[
S_{total}=\frac{1}{(1-p)+\frac{p}{s}}
]

Example: if sorting is 20% of frame time and becomes four times faster:

[
S_{total}=\frac{1}{0.8+0.2/4}=1.176
]

That is at most about 17.6% faster overall, assuming all other costs remain unchanged. This is why the largest-looking algorithm is not automatically the best target.

## 5. Memory locality and data-oriented layout

A note update often reads a small subset of fields: time, lane, side, sustain state, position, and hit flags. If those fields are scattered among large objects and unrelated state, the CPU may spend more time waiting for memory than doing arithmetic.

For a data layout experiment, compare:

1. Existing object/list traversal.
2. A compact read-only array of primitive hot fields.
3. A compact array plus stable index back to the original note object.

The compact representation must never become a second source of truth. Gameplay mutation remains on the original note objects unless a separately verified design proves otherwise.

Measure:
- Time per active note.
- Allocations per frame.
- GC pause distribution.
- Memory retained per chart.
- Cache-miss counters where the Android profiling environment exposes them.

Do not assume a structure-of-arrays layout wins on every workload. The extra indirection and synchronization cost can erase the locality benefit.

## 6. Bounded work queues and backlog stability

For deferred, non-gameplay-critical preparation, model the queue as:

[
Q_{t+1}=\max(0,Q_t+A_t-C_t)
]

where (A_t) is work arriving during frame (t), and (C_t) is work completed during that frame.

A queue is stable only when its long-run service capacity exceeds its long-run arrival rate:

[
\mathbb{E}[A_t]<\mathbb{E}[C_t]
]

This model is suitable for skin baking, cache warmup, previews, or background parsing. It is **not permission to defer input, hit detection, note timing, or required gameplay callbacks**.

If a gameplay backlog occurs, the system must preserve every note and the original semantics. It must not silently delete, coalesce, or mark chart entries complete merely to make the queue smaller.

## 7. Adaptive control without visual or timing damage

An adaptive controller may adjust only safe preparation work. A possible smoothed frame-cost estimate is:

[
\hat T_t=\alpha T_t+(1-\alpha)\hat T_{t-1},\quad 0<\alpha\leq1
]

Use separate high and low thresholds (hysteresis) so a noisy single frame does not cause rapid mode switching.

The controller may:
- Increase/decrease background preparation per frame.
- Pause optional cache warmup when gameplay load rises.
- Choose a sorting strategy based on measured disorder and list size.

The controller may not:
- Change chart timestamps or hit windows.
- Reduce note or sustain counts.
- Skip animation frames.
- change the note atlas resolution.
- Delay player input or required hit evaluation.

## 8. Benchmark design

Each experiment needs a baseline and an optimized build using the same:

- Android device and OS build.
- Chart file and chart hash.
- Song speed, scroll direction, zoom, and visual settings.
- BotPlay/player mode and Lua/modchart state.
- Display refresh rate and thermal starting condition.

Record at least:
- Median frame time.
- 95th and 99th percentile frame time.
- 1% low FPS and minimum FPS.
- Per-phase CPU time: spawn, skip, note update, sustain update, sort, event/script work, draw submission.
- Peak memory and GC pause time.
- Notes processed, notes spawned, notes hit, notes missed, and sustain pieces processed.

Run multiple repetitions. Report median and spread, not just the single best run. A change is accepted only when the performance improvement is repeatable and all correctness checks pass.

### Required workload matrix

| Workload | What it isolates |
|---|---|
| Small sorted chart | Baseline overhead |
| Large sorted chart | Linear traversal and memory pressure |
| Large chart with many simultaneous notes | Spawn and hit burst behavior |
| Dense sustain chart | Sustain update, clipping, and hitbox cost |
| Deliberately disordered chart input | Adaptive chart sorting |
| Lua/modchart chart | Compatibility fallback cost |
| Long BotPlay chart | Backlog and event processing |
| Seek/restart at equal timestamps | Cursor boundary correctness |

## 9. Correctness/property tests

Use deterministic randomized input to compare optimized paths against a simple reference implementation.

### Upper-bound search

For every sorted timestamp array and target (t), verify:

- Every item before the returned index has timestamp (leq t).
- Every item at or after the returned index has timestamp (>t).
- Duplicate timestamps at (t) are all included in the consumed prefix.
- Empty arrays and targets before/after the range work.

### Stable sorting

For randomized notes, verify:
- Output timestamps/Y positions are ordered.
- Equal-key items retain their original relative order.
- The output contains exactly the same object identities as the input.
- No note or sustain segment is lost or duplicated.

### Gameplay parity

For identical chart/input sequences, compare the reference and optimized paths for:
- Hit/miss decisions.
- Score, combo, accuracy, and NPS.
- Character/receptor animation triggers.
- Event ordering and Lua-visible callbacks.
- Final chart-entry accounting.

## 10. Immediate source audit

The current mobile BotPlay spawn path has a per-frame overdue-note processing cap and a subsequent cleanup branch that can advance the unspawn cursor past very late ordinary notes. That behavior must be reviewed against the hard requirement to preserve every chart note. Before any further BotPlay optimization, create a regression test proving that every chart entry receives the intended processing outcome and that no entry disappears from accounting.

This is a correctness audit item, not a measured performance win.

## 11. Prioritized experiment queue

1. **Validate phase timers**: confirm timers include the intended code and do not materially distort the measured path.
2. **BotPlay accounting audit**: prove every chart entry is processed exactly once, including large overdue bursts.
3. **Sort break-even study**: measure the existing insertion/merge threshold across realistic active-note counts and inversion rates.
4. **Hot-field locality prototype**: compare compact read-only note fields against current object access.
5. **Spawn/event cursor audit**: verify monotonic progression and seek invalidation.
6. **Bounded chart parsing prototype**: measure peak memory and load time before considering a streaming parser.
7. **Optional-work controller**: only after the previous measurements, adapt non-critical preparation using frame-time feedback.

## References

- Data-oriented design and temporal/spatial locality: https://luatic.dev/posts/data-oriented-design/
- Game Programming Patterns, Data Locality: https://gameprogrammingpatterns.com/data-locality.html
- Real-Time Collision Detection, Optimization chapter: https://www.r-5.org/files/books/computers/algo-list/realtime-3d/Christer_Ericson-Real-Time_Collision_Detection-EN.pdf
- Data-oriented optimization techniques, including prefix sums and SIMD: https://www.dataorienteddesign.com/dodbook/node9.html


## 12. Reuse mathematics: reducing repeated work safely

The target is not to force every group of 20 operations into one operation. The valid target is to identify calculations whose inputs are identical and whose result remains valid. Reuse is safe only while the complete input key is unchanged.

### Common-subexpression elimination

If a pure expression is evaluated for each of (m) objects but depends only on a shared key, compute it once per distinct key:

[
C_{naive}=mC_f
]

[
C_{grouped}=uC_f+mC_{lookup}
]

where (u) is the number of distinct keys and (u\le m). Reuse is beneficial when:

[
(m-u)C_f>mC_{lookup}+C_{invalidation}
]

For example, if 20 notes share exactly the same scroll multiplier and timing scale, those shared values can be calculated once for the group. Per-note lane, hit state, position, and timing must remain individual.

### Memoization break-even and cache size

For a deterministic function (f(x)), let:
- (C_f) be the cost of computing it.
- (C_h) be the cache lookup cost.
- (C_s) be the cost of storing a new result.
- (r) be the number of repeated requests per key.

Without caching:

[
C_0=rC_f
]

With caching:

[
C_1=C_f+(r-1)C_h+C_s
]

Caching wins only if:

[
(r-1)(C_f-C_h)>C_s
]

The cache must be bounded. A cache entry must include every input that affects the result, or be invalidated when any such input changes. For chart-derived data, candidate invalidation events include chart replacement, speed changes, scroll-direction changes, screen resize, modchart activation, and seek/restart where applicable.

### Prefix sums for repeated range totals

If many queries ask for the sum of values in a range, build a prefix array once:

[
P_0=0,\qquad P_{i+1}=P_i+a_i
]

Then any half-open range sum is:

[
\sum_{i=l}^{r-1}a_i=P_r-P_l
]

Building the prefix array costs (O(N)); each range query costs (O(1)). This is useful only for immutable or versioned data. If values change frequently, the update cost must be included; a stale prefix sum is a correctness bug.

Potential chart uses to investigate: cumulative section counts, immutable event counts by time bucket, and precomputed metadata for chart-loading progress. Do not use prefix sums for live hit state or mutable health/score.

### Amortized cost of incremental preparation

If a one-time preparation of cost (P) supports (q) later queries, the average cost per query is:

[
C_{avg}=\frac{P+qC_q}{q}=\frac{P}{q}+C_q
]

Preparation is worthwhile when its cost is repaid over enough queries and does not delay first playable frame beyond the load-time budget. Measure cold-start and warm-start separately.

### Vectorization and batching limit

For (n) independent values, a scalar loop costs approximately:

[
T_s=n(c_{load}+c_{op}+c_{store})
]

A vectorized batch of width (w) has a simplified model:

[
T_v=\left\lceil\frac{n}{w}\right\rceil(c_{vector}+c_{load,v}+c_{store,v})+T_{tail}
]

This is only a hypothesis. Haxe target, hxcpp output, alignment, branches, and Android CPU support determine whether vectorization actually occurs. Verify generated native code or profiler results before claiming SIMD gains. Never batch across dependencies that change note ordering or hit decisions.

### Duplicate-work ratio

For a measured hot operation, count total executions (E) and unique input keys (U):

[
D=1-\frac{U}{E}
]

A high (D) means repeated inputs may exist, but it does not prove caching is faster. Pair it with the break-even inequality above and measure cache misses, allocations, and invalidation frequency.

## 13. Experiment card: shared chart transforms

Hypothesis: some chart transforms are constant across many notes in the same section or frame and are recomputed unnecessarily.

1. Instrument candidate expressions and record execution count, distinct input tuples, and time.
2. Separate globally shared values from per-note values.
3. Prototype a local immutable snapshot for the shared values, scoped to one update or chart version.
4. Compare the baseline and prototype on small, dense, sustain-heavy, and Lua/modchart charts.
5. Verify bit-for-bit or tolerance-defined parity for note positions and exact parity for hit decisions and event order.
6. Reject the change if cache lookup, invalidation, memory, or branch costs exceed saved computation.

Acceptance criteria:
- No note, sustain, event, or callback is lost or duplicated.
- No timestamp, hit window, lane, or draw-order behavior changes.
- Median and tail frame times improve repeatedly on the target Android device.
- Cold chart load and peak memory do not regress beyond the agreed budget.
- The benchmark report includes execution count reduction as well as elapsed time.

## 14. What must never be collapsed into one calculation

Do not merge calculations merely because their formulas look similar. Two notes can have different strum times, lanes, sides, sustain states, hit windows, modchart transforms, or animation states. A shared result is valid only if all dependencies match. Correctness takes priority over a lower operation count.
