@echo off
rem Starts update-doctor. Windows asks for administrator rights.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0updatedoc.ps1"
