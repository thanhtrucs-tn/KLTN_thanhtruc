@echo off
setlocal
cd /d "%~dp0"

set "PORT=8081"

REM Khoi dong backend + PostgreSQL bang Docker (doi den khi healthy)
echo [BE] Dang khoi dong backend + PostgreSQL...
pushd "%~dp0Project_GiaLap\sos_care_backend_v2"
call npm run docker:up
if errorlevel 1 (
    echo [BE] Khong khoi dong duoc backend. Kiem tra Docker Desktop roi chay lai.
    popd
    pause
    exit /b 1
)
popd
echo [BE] Backend san sang tai http://localhost:%PORT%
echo.

REM Tu lay IP LAN (Wi-Fi) cua laptop de dien thoai goi duoc backend
set "LAN_IP="
for /f "usebackq delims=" %%a in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\get_lan_ip.ps1"`) do set "LAN_IP=%%a"

REM Tu nhan dien thoai Android dang cam cap
set "PHONE_ID="
for /f "usebackq delims=" %%a in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\get_phone_id.ps1"`) do set "PHONE_ID=%%a"

echo ============================================
echo   SOS Care - Chay backend + app Flutter
echo ============================================
echo   IP laptop (Wi-Fi): %LAN_IP%
if "%PHONE_ID%"=="" (echo   Dien thoai: khong thay) else (echo   Dien thoai: %PHONE_ID%)
echo.
echo   1. Dien thoai (debug, hot reload)
echo   2. Chrome (web)
echo   3. Dien thoai + Chrome cung luc
echo.
set /p "CHOICE=Chon 1-3: "

if "%CHOICE%"=="1" goto phone_debug
if "%CHOICE%"=="2" goto chrome
if "%CHOICE%"=="3" goto phone_and_chrome
echo Lua chon khong hop le.
pause
exit /b 1

:need_ip
if "%LAN_IP%"=="" (
    echo Khong tu lay duoc IP LAN.
    set /p "LAN_IP=Nhap IPv4 cua laptop (xem bang ipconfig): "
)
if "%LAN_IP%"=="" (
    echo Chua co IP, dung lai.
    pause
    exit /b 1
)
exit /b 0

:need_web
REM Du an chua co thu muc web thi them vao (chi them file, khong sua code)
if not exist "%~dp0web" (
    echo Du an chua ho tro web, dang them ho tro web...
    flutter create . --platforms=web
)
exit /b 0

:need_phone
if "%PHONE_ID%"=="" (
    echo Khong thay dien thoai. Cam cap, bat Go loi USB roi chay lai.
    pause
    exit /b 1
)
exit /b 0

:phone_debug
call :need_phone
if errorlevel 1 exit /b 1
call :need_ip
if errorlevel 1 exit /b 1
flutter run -d %PHONE_ID% --dart-define=API_URL=http://%LAN_IP%:%PORT%
goto end

:chrome
call :need_web
flutter run -d chrome
goto end

:phone_and_chrome
call :need_phone
if errorlevel 1 exit /b 1
call :need_ip
if errorlevel 1 exit /b 1
start "SOS Care - Dien thoai" cmd /k flutter run -d %PHONE_ID% --dart-define=API_URL=http://%LAN_IP%:%PORT%
call :need_web
start "SOS Care - Chrome" cmd /k flutter run -d chrome
goto end

:end
pause
endlocal
