@echo off
chcp 65001 >nul
echo ============================================================
echo   THU THAP DU LIEU WEBCAM THAT (NUA THAN - 9 HANH DONG)
echo ============================================================
cd /d "%~dp0cv_engine"
.venv\Scripts\python.exe collect_data.py --mode upper_body --all --samples 10
echo.
echo Dang huan luyen lai mo hinh voi du lieu moi...
.venv\Scripts\python.exe train.py --mode upper_body --arch all --rebuild-data --epochs 24
.venv\Scripts\python.exe evaluate.py --mode upper_body
pause
