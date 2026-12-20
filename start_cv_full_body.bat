@echo off
chcp 65001 >nul
echo ============================================================
echo   QUYEN VUONG DUONG PHO - CV ENGINE (CHE DO TOAN THAN - DU PHONG)
echo   Dung cach webcam 2 - 2.5m de thay ro tu dau den chan.
echo   [C] Hieu chinh tu the | [M] Doi che do | [1/2/3] Doi Model | [Q] Thoat
echo ============================================================
cd /d "%~dp0cv_engine"
.venv\Scripts\python.exe realtime_controller.py --mode full_body --arch tcn
pause
