@echo off
rem Imports the project, runs every headless test, then runs the game for a few
rem seconds. Everything is written to checks_log.txt next to this file.
cd /d "%~dp0"
set GODOT=GodotEngine\Godot_v4.7.2-stable_win64.exe
echo ===== IMPORT > checks_log.txt
"%GODOT%" --headless --path WebSwingAuto --import >> checks_log.txt 2>&1
for %%t in (test_pendulum_rope_solver test_city_layout test_combat test_controller_layout test_comic_visual_mode test_legacy_spring_solver test_traversal_math test_web_zip_steering test_camera_diagonal_steering test_wall_crawl_math test_presentation_orientation test_mixamo_hero_presentation test_input_display test_camera_independence test_combat_controls test_display_settings test_city_visuals test_pipeline_animations test_swing_camera_manual test_animation_cache test_thug_models test_web_facing test_camera_shake test_web_strike test_lock_on test_suits test_swing_release test_wall_sprint test_rope_catch) do (
  echo ===== %%t >> checks_log.txt
  "%GODOT%" --headless --path WebSwingAuto -s tests/%%t.gd >> checks_log.txt 2>&1
  call echo exit code %%errorlevel%% >> checks_log.txt
)
echo ===== GAME RUN 600 frames >> checks_log.txt
"%GODOT%" --headless --path WebSwingAuto --quit-after 600 >> checks_log.txt 2>&1
echo ===== DONE >> checks_log.txt
rem Optional, non-blocking: "run_checks.bat bench" also runs the 60 s benchmark
rem (results go to benchmark_log.txt; never affects the checks above).
if /i "%~1"=="bench" call run_benchmark.bat checks
