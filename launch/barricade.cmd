@echo off
rem The barricade by the lift, scene 1: world/barricade.gd and scripts/barricade_stage.gd. Mouse to aim and fire, A and D to step aside, the cover key to get down.
powershell -NoProfile -ExecutionPolicy Bypass -Command "& '%~dp0..\godot\run.ps1' -- --scene res://scenes/barricade.tscn"
if errorlevel 1 pause
