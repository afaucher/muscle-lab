@echo off
rem The hospital ward, scene 1: world/ward.gd and scripts/ward_stage.gd. Mouse to aim and fire, A and D to step aside, the cover key to get down.
powershell -NoProfile -ExecutionPolicy Bypass -Command "& '%~dp0..\godot\run.ps1' -- --scene res://scenes/ward.tscn"
if errorlevel 1 pause
