# Performance report

2026-12-15. `run_benchmark.bat` route (60 s), 1280x720 window, uncapped, gl_compatibility, editor build of Godot 4.7.2. Intel i7-1065G7 with Iris Plus Graphics. Three runs per version.

| | Before (`eb5e7c8`) | Stage 1 |
|---|---|---|
| Average FPS | 149.9 / 149.9 / 156.4 | 151.3 / 153.8 / 158.0 |
| 1% low FPS | 65.1 / 64.3 / 78.6 | 66.3 / 72.0 / 85.0 |
| Worst frame (ms) | 29.2 / 27.7 / 26.0 | 41.5 / 35.1 / 21.6 |
| Frames over 33 ms | 0 / 0 / 0 | 2 / 1 / 0 |
| Physics monitor average (ms) | 4.65 / 4.41 / 4.41 | 3.79 / 3.86 / 3.64 |
| Peak static memory (MB) | 72 / 72 / 72 | 73 / 73 / 73 |
| Peak video memory (MB) | 106 / 106 / 106 | 104 / 100 / 104 |

- No regression in average or 1% low FPS.
- All three frames over 33 ms were in the fight section with no line attached, so this change is an unlikely cause. They appeared only in Stage 1 runs, so this is worth watching.
- The benchmark logged 0 errors and 0 warnings. Both versions report two small leaked textures (87 KB each) on exit.
- Not measured: long-session memory growth, and an exported release build.
