@echo off
setlocal EnableExtensions
cd /d "%~dp0"
set "OPEN=0"
for %%A in (%*) do (
  if /i "%%~A"=="--open" ( set "OPEN=1" ) else if /i "%%~A"=="--help" ( goto :usage ) else if /i "%%~A"=="-h" ( goto :usage ) else ( call :usage & exit /b 2 )
)

echo.
echo [formshot] == checking the tools
if not exist src-tauri\tauri.conf.json ( echo [formshot] src-tauri\tauri.conf.json is missing; the desktop shell is not there yet & exit /b 1 )
where python >nul 2>nul || ( echo [formshot] Python 3.12 or newer is needed: https://www.python.org/downloads/ & exit /b 1 )
where node >nul 2>nul || ( echo [formshot] Node 22 or newer is needed: https://nodejs.org & exit /b 1 )
where cargo >nul 2>nul || ( echo [formshot] Rust is needed: https://rustup.rs & exit /b 1 )
for /f "tokens=1 delims=." %%V in ('node -p "process.versions.node"') do if %%V LSS 22 ( echo [formshot] Node 22 or newer is needed, this is Node %%V: https://nodejs.org & exit /b 1 )
where claude >nul 2>nul && ( echo [formshot] Claude Code found; the app's terminal dock and Chat can start it ) || ( echo [formshot] Claude Code is not installed; the app builds without it: https://claude.com/claude-code )
for /f "tokens=2" %%T in ('rustc -vV ^| findstr /b "host:"') do set "TRIPLE=%%T"

echo.
echo [formshot] == installing the service, the engine and the window
call formshot.bat install || goto :failed

echo.
echo [formshot] == installing the desktop packages
call formshot.bat install-desktop || goto :failed

echo.
echo [formshot] == building the window
call formshot.bat build || goto :failed

echo.
echo [formshot] == freezing the service into the app's sidecar
call formshot.bat freeze || goto :failed
if not exist "src-tauri\binaries\formshot-engine-backend-%TRIPLE%.exe" ( echo [formshot] src-tauri\binaries\formshot-engine-backend-%TRIPLE%.exe is missing after the freeze & goto :failed )

echo.
echo [formshot] == building the desktop app (the first build compiles several hundred Rust crates)
call frontend\node_modules\.bin\tauri build || goto :failed

echo.
echo [formshot] done. The installers are in src-tauri\target\release\bundle (msi and nsis)
if "%OPEN%"=="1" start "" "src-tauri\target\release\bundle"
exit /b 0

:failed
echo.
echo [formshot] the build stopped at the step above; fix what it says and run build_app.bat again
exit /b 1

:usage
echo build_app.bat           build the FormShot desktop app on Windows, start to finish
echo   --open                open the folder with the installers when the build is done
exit /b 0
