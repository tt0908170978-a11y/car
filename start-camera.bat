@echo off
title Live Camera - Local Server
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0serve-camera.ps1"
if errorlevel 1 pause
