@echo off
setlocal EnableExtensions EnableDelayedExpansion

REM ============================================================================
REM emu-root.cmd - Rooted Android 12 Emulator Launcher for Windows
REM ============================================================================

if defined ANDROID_HOME (
    set "SDK=%ANDROID_HOME%"
) else if defined ANDROID_SDK_ROOT (
    set "SDK=%ANDROID_SDK_ROOT%"
) else (
    set "SDK=%LOCALAPPDATA%\Android\Sdk"
)

set "ANDROID_HOME=%SDK%"
if not defined ANDROID_AVD_HOME set "ANDROID_AVD_HOME=%USERPROFILE%\.android\avd"
if not defined EMU_ROOT_AVD set "EMU_ROOT_AVD=Pixel_7_API_31_Rooted"
set "AVD=%EMU_ROOT_AVD%"
set "ADB=%SDK%\platform-tools\adb.exe"
set "EMULATOR=%SDK%\emulator\emulator.exe"
set "BOOT_TIMEOUT=180"
set "EXTRA_ARGS="
set "PRESET="
set "OPT_RAM="
set "OPT_CORES="
set "OPT_STORAGE="

:parse_args
if "%~1"=="" goto after_args
if /I "%~1"=="-h" goto show_help
if /I "%~1"=="--help" goto show_help
if /I "%~1"=="--status" goto cmd_status
if /I "%~1"=="--stop" goto cmd_stop
if /I "%~1"=="--shell" goto cmd_shell
if /I "%~1"=="--root" goto cmd_root_shell
if /I "%~1"=="--avd" (
    if "%~2"=="" (
        echo [ERROR] --avd requires an AVD name.
        exit /b 1
    )
    set "AVD=%~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--preset" (
    if "%~2"=="" (
        echo [ERROR] --preset requires a preset name ^(low, medium, high, ultra^).
        exit /b 1
    )
    set "PRESET=%~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--ram" (
    if "%~2"=="" (
        echo [ERROR] --ram requires a value in MB ^(e.g. 6144^).
        exit /b 1
    )
    set "OPT_RAM=%~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--cores" (
    if "%~2"=="" (
        echo [ERROR] --cores requires a core count ^(e.g. 6^).
        exit /b 1
    )
    set "OPT_CORES=%~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--storage" (
    if "%~2"=="" (
        echo [ERROR] --storage requires a size ^(e.g. 16G^).
        exit /b 1
    )
    set "OPT_STORAGE=%~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--headless" (
    set "EXTRA_ARGS=!EXTRA_ARGS! -no-window -no-audio"
    shift
    goto parse_args
)
if /I "%~1"=="--wipe" (
    set "EXTRA_ARGS=!EXTRA_ARGS! -wipe-data"
    shift
    goto parse_args
)
set "EXTRA_ARGS=!EXTRA_ARGS! %~1"
shift
goto parse_args

:after_args
if not exist "%ADB%" (
    echo [ERROR] adb.exe not found at "%ADB%".
    echo         Run install-windows.ps1 or set ANDROID_HOME.
    exit /b 1
)
if not exist "%EMULATOR%" (
    echo [ERROR] emulator.exe not found at "%EMULATOR%".
    echo         Run install-windows.ps1 or set ANDROID_HOME.
    exit /b 1
)

"%ADB%" devices | findstr /R "^emulator-.*device" >nul 2>&1
if %ERRORLEVEL%==0 (
    echo Emulator is already running:
    "%ADB%" devices -l
    exit /b 0
)

if defined PRESET (
    if /I "!PRESET!"=="low" (
        if not defined OPT_RAM set "OPT_RAM=2048"
        if not defined OPT_CORES set "OPT_CORES=2"
        if not defined OPT_STORAGE set "OPT_STORAGE=4G"
    ) else if /I "!PRESET!"=="medium" (
        if not defined OPT_RAM set "OPT_RAM=4096"
        if not defined OPT_CORES set "OPT_CORES=4"
        if not defined OPT_STORAGE set "OPT_STORAGE=8G"
    ) else if /I "!PRESET!"=="high" (
        if not defined OPT_RAM set "OPT_RAM=6144"
        if not defined OPT_CORES set "OPT_CORES=6"
        if not defined OPT_STORAGE set "OPT_STORAGE=16G"
    ) else if /I "!PRESET!"=="ultra" (
        if not defined OPT_RAM set "OPT_RAM=8192"
        if not defined OPT_CORES set "OPT_CORES=6"
        if not defined OPT_STORAGE set "OPT_STORAGE=32G"
    ) else (
        echo [ERROR] Unknown preset "!PRESET!". Use: low, medium, high, ultra.
        exit /b 1
    )
)

set "APPLY_HW="
if defined OPT_RAM set "APPLY_HW=1"
if defined OPT_CORES set "APPLY_HW=1"
if defined OPT_STORAGE set "APPLY_HW=1"
if defined APPLY_HW (
    set "CONFIG_INI=%ANDROID_AVD_HOME%\%AVD%.avd\config.ini"
    if exist "!CONFIG_INI!" (
        powershell -NoProfile -Command "$p=$env:CONFIG_INI;$ls=@(Get-Content $p);$m=@{'hw.ramSize'=$env:OPT_RAM;'hw.cpu.ncore'=$env:OPT_CORES;'disk.dataPartition.size'=$env:OPT_STORAGE};foreach($k in $m.Keys){$v=$m[$k];if($v){$pat='^\s*'+[regex]::Escape($k)+'\s*=';$f=$false;for($i=0;$i -lt $ls.Count;$i++){if($ls[$i]-match $pat){$ls[$i]=$k+' = '+$v;$f=$true}}if(-not $f){$ls+=$k+' = '+$v}}};Set-Content -Path $p -Value $ls -Encoding ASCII"
        if !ERRORLEVEL! neq 0 (
            echo [ERROR] Failed to update "!CONFIG_INI!".
            exit /b 1
        )
        echo Updated %AVD% config ^(RAM=!OPT_RAM! MB, Cores=!OPT_CORES!, Storage=!OPT_STORAGE!^)
    ) else (
        echo [WARN] AVD config not found at "!CONFIG_INI!"; skipping hardware config update.
    )
)

for /d %%d in ("%TEMP%\AndroidEmulator\emu-crash-*") do rd /s /q "%%d" >nul 2>&1

echo Starting %AVD% (Android 12 Play Store + Magisk Root, Cold Boot)...
start "" "%EMULATOR%" -avd "%AVD%" -no-snapshot -no-metrics %EXTRA_ARGS%

echo Waiting for emulator to boot (timeout %BOOT_TIMEOUT%s)...
set /a ELAPSED=0
:wait_adb
"%ADB%" devices | findstr /R "^emulator-.*device" >nul 2>&1
if not %ERRORLEVEL%==0 (
    if !ELAPSED! GEQ %BOOT_TIMEOUT% (
        echo [ERROR] Timed out waiting for emulator ADB connection after %BOOT_TIMEOUT%s.
        exit /b 1
    )
    timeout /t 2 /nobreak >nul
    set /a ELAPSED+=2
    goto wait_adb
)

:wait_boot
set "BOOT="
for /f "delims=" %%i in ('"%ADB%" -e shell getprop sys.boot_completed 2^>nul') do set "BOOT=%%i"
if not "%BOOT%"=="1" (
    if !ELAPSED! GEQ %BOOT_TIMEOUT% (
        echo [ERROR] Timed out waiting for Android boot_completed after %BOOT_TIMEOUT%s.
        exit /b 1
    )
    timeout /t 2 /nobreak >nul
    set /a ELAPSED+=2
    goto wait_boot
)

"%ADB%" devices -l
echo Ready! Use "emu-root --root" or "adb -e shell su" for root shell, or open Magisk app inside Android.
exit /b 0

:cmd_status
if not exist "%ADB%" (
    echo [ERROR] adb.exe not found at "%ADB%".
    exit /b 1
)
echo ANDROID_HOME     : %SDK%
echo ANDROID_AVD_HOME : %ANDROID_AVD_HOME%
echo Default AVD      : %AVD%
echo.
"%ADB%" devices -l
exit /b 0

:cmd_stop
if not exist "%ADB%" (
    echo [ERROR] adb.exe not found at "%ADB%".
    exit /b 1
)
echo Stopping running Android emulator...
"%ADB%" -e emu kill >nul 2>&1
if %ERRORLEVEL%==0 (
    echo Emulator stop signal sent.
) else (
    echo No running emulator found.
)
exit /b 0

:cmd_shell
"%ADB%" -e shell
exit /b %ERRORLEVEL%

:cmd_root_shell
"%ADB%" -e shell su
exit /b %ERRORLEVEL%

:show_help
echo Usage: emu-root [OPTIONS] [EXTRA_EMULATOR_ARGS...]
echo.
echo Options:
echo   --avd ^<name^>      Use a custom AVD name ^(default: %AVD%^)
echo   --preset ^<name^>   Apply hardware preset before boot ^(low^|medium^|high^|ultra^)
echo   --ram ^<MB^>        Set AVD RAM in MB before boot ^(e.g. 6144^)
echo   --cores ^<N^>       Set AVD CPU cores before boot ^(e.g. 6^)
echo   --storage ^<size^>  Set AVD data partition size before boot ^(e.g. 16G^)
echo   --headless        Start emulator without window/audio ^(-no-window -no-audio^)
echo   --wipe            Wipe user data before booting ^(-wipe-data^)
echo   --status          Show SDK paths and connected ADB devices
echo   --stop            Stop the currently running emulator
echo   --shell           Open an interactive ADB shell on the emulator
echo   --root            Open a Magisk root shell ^(adb -e shell su^)
echo   -h, --help        Show this help message
echo.
echo Presets ^(applied before boot^):
echo   low     2048 MB RAM, 2 cores, 4G storage
echo   medium  4096 MB RAM, 4 cores, 8G storage
echo   high    6144 MB RAM, 6 cores, 16G storage
echo   ultra   8192 MB RAM, 6 cores, 32G storage
echo.
echo Environment Variables:
echo   ANDROID_HOME      Path to Android SDK (default: %%LOCALAPPDATA%%\Android\Sdk)
echo   ANDROID_AVD_HOME  Path to AVD directory (default: %%USERPROFILE%%\.android\avd)
echo   EMU_ROOT_AVD      Default AVD name (default: Pixel_7_API_31_Rooted)
exit /b 0
