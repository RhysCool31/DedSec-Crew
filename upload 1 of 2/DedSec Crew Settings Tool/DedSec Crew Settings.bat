@echo off
title DedSec Crew settings
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0DedSecCrewWindow.ps1"
