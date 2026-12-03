@echo off
title MBF K3S PORTPROXY
REM ============================================================
REM  Chay file nay nhu ADMIN (chuot phai -> Run as administrator)
REM  Muc dich: Windows -> WSL2 (localhost forwarding tren may nay hong)
REM  Chay lai sau moi lan WSL restart (IP WSL doi)
REM ============================================================
setlocal
for /f "tokens=1" %%i in ('wsl -e hostname -I') do set WSLIP=%%i
echo WSL IP: %WSLIP%

echo.
echo Xoa portproxy cu (neu co) roi tao lai...
netsh interface portproxy delete v4tov4 listenport=443   listenaddress=127.0.0.1 >nul 2>&1
netsh interface portproxy delete v4tov4 listenport=6443  listenaddress=127.0.0.1 >nul 2>&1
netsh interface portproxy delete v4tov4 listenport=30080 listenaddress=127.0.0.1 >nul 2>&1

netsh interface portproxy add v4tov4 listenaddress=127.0.0.1 listenport=443   connectaddress=%WSLIP% connectport=443
netsh interface portproxy add v4tov4 listenaddress=127.0.0.1 listenport=6443  connectaddress=%WSLIP% connectport=6443
netsh interface portproxy add v4tov4 listenaddress=127.0.0.1 listenport=30080 connectaddress=%WSLIP% connectport=30080

echo.
echo Ket qua:
netsh interface portproxy show all
echo.
echo Xong. Rancher: https://localhost  |  Demo: http://localhost:30080
pause
