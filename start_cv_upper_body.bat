@echo off
chcp 65001 >nul
echo ============================================================
echo   QUYEN VUONG DUONG PHO - CV ENGINE (MEDIAPIPE HANDS 21-PT)
echo   Phim nong trong cua so camera:
echo     [C] Hieu chinh vi tri trung tam | [R] Reset bo loc | [Q] Thoat
echo ============================================================
cd /d "%~dp0cv_engine"
if exist ".venv\Scripts\python.exe" (
    .venv\Scripts\python.exe realtime_controller.py
) else (
    python realtime_controller.py
)
pause
