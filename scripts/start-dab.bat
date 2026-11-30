@echo off
cd /d "%~dp0"
if not exist "..\config\.env" (
  echo config\.env not found. Run npm install first and edit the .env file in the config folder.
  exit /b 1
)
for /f "usebackq eol=# tokens=1,* delims==" %%a in ("..\config\.env") do set "%%a=%%b"

set "DOTNET_ROOT=%~dp0..\.tools\dab-tool\dotnet"
set "PATH=%~dp0..\.tools\dab-tool;%DOTNET_ROOT%;%PATH%"

setlocal EnableDelayedExpansion

set DAB_PID=

curl -s http://localhost:5000/ >nul 2>&1

if errorlevel 1 (
    echo DAB is not running. Starting...

    for /f %%i in ('powershell -NoProfile -Command ^
        "(Start-Process cmd.exe -WindowStyle Hidden -ArgumentList '/c dab.cmd start --config ..\config\dab-config.json > ..\logs\dab.log 2>&1' -PassThru).Id"') do set DAB_PID=%%i

    rem Wait until our endpoint is available before continuing:
    :waitfordab
      curl -s http://localhost:5000/ 
      rem >nul 2>&1

      if errorlevel 1 (
          echo Waiting for DAB to start...
          timeout /t 1 >nul
          goto waitfordab
      )

    for /f %%P in ('powershell -NoProfile -Command "(Get-NetTCPConnection -LocalPort 5000 -State Listen).OwningProcess"') do set DAB_PID=%%P
    echo DAB PID=!DAB_PID!

    echo DAB is ready.
) else (
    for /f "tokens=5" %%P in ('netstat -ano ^| findstr ":5000" ^| findstr "LISTENING"') do (
        set DAB_PID=%%P
        goto found
    )
    :found
        if not defined DAB_PID (
        echo It looked like DAB was running but we cannot find it. Check if DAB is running and kill it if necessary, then try again.
        exit /b 1
    )
    echo DAB is already running.
)

rem Wait until DAB exits
:loop
tasklist /FI "PID eq !DAB_PID!" | find "!DAB_PID!" >nul
if errorlevel 1 goto done

powershell -NoProfile -Command "Start-Sleep -Seconds 2"
goto loop

:done
echo DAB exited