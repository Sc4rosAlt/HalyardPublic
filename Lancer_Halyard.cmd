@echo off
rem Halyard : ouvre le menu (lancer le jeu, le regler).
start "" powershell -NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File "%~dp0halyard\menu.ps1"
