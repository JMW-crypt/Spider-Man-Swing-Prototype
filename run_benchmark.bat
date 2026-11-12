@echo off
rem Runs the scripted ~60 s benchmark route in a normal (non-headless) window at
rem 1280x720 and appends the results to benchmark_log.txt next to this file.
rem
rem   run_benchmark.bat                 one run, label "run"
rem   run_benchmark.bat baseline        one run labelled "baseline"
rem   run_benchmark.bat baseline 0.85   ... with the 3D render scale at 0.85
rem   run_benchmark.bat soak 1.0 600    10-minute soak (memory sampled every 30 s)
rem
rem "Release-like": no editor, no --verbose, no debug collision/navigation drawing,
rem vsync and the FPS cap off so the numbers show real headroom. The engine binary
rem is still the editor build (no export templates installed), so absolute numbers
rem are a little pessimistic versus an exported game; comparisons between runs hold.
cd /d "%~dp0"
set GODOT=GodotEngine\Godot_v4.7.2-stable_win64.exe
set LABEL=%~1
if "%LABEL%"=="" set LABEL=run
set SCALE=%~2
if "%SCALE%"=="" set SCALE=1.0
set SOAK=%~3
if "%SOAK%"=="" (
  "%GODOT%" --path WebSwingAuto --resolution 1280x720 --position 40,40 -- --benchmark --label=%LABEL% --scale=%SCALE%
) else (
  "%GODOT%" --path WebSwingAuto --resolution 1280x720 --position 40,40 -- --soak=%SOAK% --label=%LABEL% --scale=%SCALE%
)
echo Results appended to %~dp0benchmark_log.txt
