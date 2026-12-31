@echo off
rem Opens the Lab: design a body, its joints and its movements. lab.cmd <name> opens lab\bodies\<name>.json
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0lab.ps1" %*
if errorlevel 1 pause
