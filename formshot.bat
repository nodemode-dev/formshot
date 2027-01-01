@echo off
setlocal
set "CALLER_DIR=%cd%"
cd /d "%~dp0"
set CMD=%1
set "SUB=%~2"
if "%CMD%"=="" set CMD=boot
if /i "%CMD%"=="boot" goto boot
if /i "%CMD%"=="dev" goto boot
if /i "%CMD%"=="install" goto install
if /i "%CMD%"=="backend" goto backend
if /i "%CMD%"=="frontend" goto frontend
if /i "%CMD%"=="build" goto build
if /i "%CMD%"=="serve" goto serve
if /i "%CMD%"=="engine" goto engine
if /i "%CMD%"=="render" goto render
if /i "%CMD%"=="cli" goto cli
if /i "%CMD%"=="install-desktop" goto installdesktop
if /i "%CMD%"=="freeze" goto freeze
if /i "%CMD%"=="desktop" goto desktop
if /i "%CMD%"=="app" goto app
if /i "%CMD%"=="doctor" goto doctor
if /i "%CMD%"=="mcp" goto mcp
if /i "%CMD%"=="--mcp" goto mcp
if /i "%CMD%"=="run" if /i "%SUB%"=="mcp" ( shift /1 & goto mcp )
if /i "%CMD%"=="script" goto script
if /i "%CMD%"=="cad" goto cad
if /i "%CMD%"=="oidn" goto oidn
if /i "%CMD%"=="i18n" goto i18n
if /i "%CMD%"=="agents" goto agents
if /i "%CMD%"=="notices" goto notices
if /i "%CMD%"=="clean" goto clean
if /i "%CMD%"=="help" goto usage
if /i "%CMD%"=="-h" goto usage
if /i "%CMD%"=="--help" goto usage
echo [formshot] unknown command: %CMD%
goto usage
:boot
if not exist frontend\src\engine\pkg\fsh_wasm.js ( where cargo >nul 2>nul && ( call "%~f0" engine wasm || echo [formshot] the browser engine was not built; the window boots without it ) )
start "formshot backend" cmd /c ""%~f0" backend"
goto frontend
:install
if not exist backend ( echo [formshot] backend is missing; the backend is not there yet & exit /b 1 )
if not exist frontend ( echo [formshot] frontend is missing; the frontend is not there yet & exit /b 1 )
if exist backend\oc_install.bat ( call backend\oc_install.bat || goto end ) else ( call :backendvenv || goto end )
where cargo >nul 2>nul || ( echo [formshot] Rust is not installed; the engine needs it. Install from https://rustup.rs & goto installfrontend )
rustup toolchain install
rustup target add wasm32-unknown-unknown
call :wasmbindgen || goto end
call "%~f0" engine || goto end
:installfrontend
if exist frontend\oc_install.bat ( call frontend\oc_install.bat || goto end ) else ( pushd frontend & call npm install & popd )
where cargo >nul 2>nul && ( call "%~f0" engine wasm || echo [formshot] the browser engine was not built; formshot engine wasm says why )
echo [formshot] done. Boot with formshot
goto end
:wasmbindgen
set "WBGV="
for /f "delims=" %%V in ('python -I setup\locked_version.py wasm-bindgen 2^>nul') do set "WBGV=%%V"
if not defined WBGV ( echo [formshot] native\Cargo.lock names no wasm-bindgen yet; wasm-bindgen-cli was not installed & exit /b 0 )
wasm-bindgen --version 2>nul | findstr /c:" %WBGV%" >nul && exit /b 0
cargo install wasm-bindgen-cli --version %WBGV% --locked
exit /b %errorlevel%
:backendvenv
where python >nul 2>nul || ( echo [formshot] Python 3.12 or newer is required & exit /b 1 )
if not exist backend\venv\Scripts\activate.bat python -m venv backend\venv || exit /b 1
call backend\venv\Scripts\activate.bat
python -m pip install --upgrade pip || exit /b 1
pip install -r backend\requirements.txt
exit /b %errorlevel%
:backend
if not exist backend ( echo [formshot] backend is missing; the backend is not there yet & exit /b 1 )
if exist backend\boot_backend.bat ( cd backend & call boot_backend.bat & goto end )
if not exist backend\venv\Scripts\activate.bat ( echo [formshot] backend venv missing, run formshot install & exit /b 1 )
call backend\venv\Scripts\activate.bat
set "SVCPORT=%FSH_PORT%"
if not defined SVCPORT set "SVCPORT=8300"
cd backend && uvicorn app.main:app --reload --host 127.0.0.1 --port %SVCPORT%
goto end
:frontend
if not exist frontend ( echo [formshot] frontend is missing; the frontend is not there yet & exit /b 1 )
if exist frontend\boot_frontend.bat ( cd frontend & call boot_frontend.bat & goto end )
if not exist frontend\node_modules ( echo [formshot] frontend packages missing, run formshot install & exit /b 1 )
cd frontend && call npm run dev
goto end
:build
if not exist frontend\package.json ( echo [formshot] frontend is not there yet & exit /b 1 )
if not exist frontend\node_modules ( pushd frontend & call npm install & popd )
if not exist frontend\src\engine\pkg\fsh_wasm.js ( where cargo >nul 2>nul && ( call "%~f0" engine wasm || echo [formshot] the browser engine was not built; the window will need the engine service ) )
cd frontend && call npm run build
goto end
:serve
set "HEADLESS="
if /i "%~2"=="--headless" set "HEADLESS=1"
if not defined HEADLESS if not exist frontend\dist\index.html ( call "%~f0" build || exit /b 1 )
if not exist backend\venv\Scripts\activate.bat ( echo [formshot] backend venv missing, run formshot install & exit /b 1 )
call backend\venv\Scripts\activate.bat
set "SVCPORT=%FORMSHOT_PORT%"
if not defined SVCPORT set "SVCPORT=%FSH_PORT%"
if not defined SVCPORT set "SVCPORT=8300"
if defined HEADLESS (
  set "FSH_DIST="
  set "FORMSHOT_STATIC="
  set "FORMSHOT_HEADLESS=1"
  echo [formshot] serving http://127.0.0.1:%SVCPORT% without the window ^(headless^)
) else (
  set "FORMSHOT_HEADLESS="
  set "FSH_DIST=%~dp0frontend\dist"
  echo [formshot] serving http://127.0.0.1:%SVCPORT%
)
cd backend && uvicorn app.main:app --host 127.0.0.1 --port %SVCPORT%
exit /b %errorlevel%
:engine
if /i "%SUB%"=="check" goto enginecheck
if /i "%SUB%"=="wasm" goto enginewasm
if not "%SUB%"=="" if /i not "%SUB%"=="build" goto usage
where cargo >nul 2>nul || ( echo [formshot] cargo not found; install Rust from https://rustup.rs & exit /b 1 )
pushd native
cargo build --workspace --release --exclude fsh-py --exclude fsh-wasm || ( popd & exit /b 1 )
popd
echo [formshot] engine built in native\target\release (formshot-engine.exe)
if not exist native\crates\fsh-py\pyproject.toml ( echo [formshot] native\crates\fsh-py has no pyproject.toml yet; the python engine module was not built & goto end )
if not exist backend\venv\Scripts\activate.bat ( echo [formshot] backend venv missing; the python engine module was not built, run formshot install & goto end )
call backend\venv\Scripts\activate.bat
where maturin >nul 2>nul || pip install maturin
pushd native\crates\fsh-py
set "CARGO_TARGET_DIR=%~dp0native\target"
maturin develop --release || ( popd & exit /b 1 )
set "CARGO_TARGET_DIR="
popd
echo [formshot] python engine module built from native\crates\fsh-py
goto end
:enginecheck
where cargo >nul 2>nul || ( echo [formshot] cargo not found; install Rust from https://rustup.rs & exit /b 1 )
pushd native
cargo check --workspace --all-targets || ( popd & exit /b 1 )
cargo clippy --version >nul 2>nul && ( cargo clippy --workspace --all-targets -- -D warnings || ( popd & exit /b 1 ) )
popd
echo [formshot] engine check clean
exit /b 0
:enginewasm
where cargo >nul 2>nul || ( echo [formshot] cargo not found; install Rust from https://rustup.rs & exit /b 1 )
findstr /c:"name = \"wasm-bindgen\"" native\Cargo.lock >nul 2>nul || ( echo [formshot] fsh-wasm has no wasm-bindgen binding yet; there is no browser engine to build & exit /b 1 )
where wasm-bindgen >nul 2>nul || ( echo [formshot] wasm-bindgen is missing: run formshot install & exit /b 1 )
pushd native
cargo build -p fsh-wasm --lib --release --target wasm32-unknown-unknown || ( popd & echo [formshot] the browser engine did not build; if the wasm32-unknown-unknown target is missing run: rustup target add wasm32-unknown-unknown & exit /b 1 )
popd
if not exist frontend\src\engine\pkg mkdir frontend\src\engine\pkg
wasm-bindgen --target web --out-dir frontend\src\engine\pkg native\target\wasm32-unknown-unknown\release\fsh_wasm.wasm || exit /b 1
echo [formshot] browser engine at frontend\src\engine\pkg\fsh_wasm_bg.wasm
exit /b 0
:render
:cli
if not exist native\target\release\formshot-engine.exe (
  where cargo >nul 2>nul || ( echo [formshot] formshot-engine is not built and cargo is not found; install Rust from https://rustup.rs & exit /b 1 )
  pushd native
  cargo build --release -q -p fsh-cli || ( popd & exit /b 1 )
  popd
)
set "ENGINE=%~dp0native\target\release\formshot-engine.exe"
cd /d "%CALLER_DIR%"
if /i "%CMD%"=="render" ( "%ENGINE%" render %2 %3 %4 %5 %6 %7 %8 %9 ) else ( "%ENGINE%" %2 %3 %4 %5 %6 %7 %8 %9 )
exit /b %errorlevel%
:installdesktop
if not exist backend\venv\Scripts\activate.bat ( echo [formshot] backend venv missing, run formshot install & exit /b 1 )
if not exist backend\requirements_desktop.txt ( echo [formshot] backend\requirements_desktop.txt is missing; the desktop packages are not listed yet & exit /b 1 )
call backend\venv\Scripts\activate.bat
pip install -r backend\requirements_desktop.txt || exit /b 1
where cargo >nul 2>nul || ( echo [formshot] Rust is not installed. Install it from https://rustup.rs then rerun formshot install-desktop & exit /b 1 )
if exist frontend\node_modules\.bin\tauri.cmd goto desktopready
pushd frontend
call npm install || ( popd & exit /b 1 )
popd
:desktopready
for /f "tokens=2" %%V in ('rustc --version') do echo [formshot] desktop toolchain ready: rustc %%V
exit /b 0
:freeze
if not exist backend\venv\Scripts\activate.bat ( echo [formshot] backend venv missing, run formshot install & exit /b 1 )
if not exist backend\formshot_engine.py ( echo [formshot] backend\formshot_engine.py is missing; the service has no frozen entry point yet & exit /b 1 )
if not exist mcp\server.py ( echo [formshot] mcp\server.py is missing; the frozen service bundles it for --mcp & exit /b 1 )
if not exist THIRD-PARTY-NOTICES.txt ( echo [formshot] THIRD-PARTY-NOTICES.txt is missing; run formshot notices first, the frozen service's selfcheck requires it & exit /b 1 )
call backend\venv\Scripts\activate.bat
python -c "import PyInstaller" 2>nul || ( echo [formshot] PyInstaller missing, run formshot install-desktop & exit /b 1 )
set "TRIPLE=%FSH_TARGET%"
if not defined TRIPLE for /f "tokens=2" %%T in ('rustc -vV 2^>nul ^| findstr /b "host:"') do set "TRIPLE=%%T"
if not defined TRIPLE ( echo [formshot] rustc not found; install Rust or set FSH_TARGET & exit /b 1 )
if not exist frontend\dist\index.html ( call "%~f0" build || exit /b 1 )
set "FSH_COLLECT="
if exist native\crates\fsh-py\pyproject.toml (
  python -c "import fsh_py" 2>nul || ( call "%~f0" engine || exit /b 1 )
  set "FSH_COLLECT=--collect-all fsh_py"
) else (
  echo [formshot] native\crates\fsh-py has no pyproject.toml yet; the sidecar is frozen without the python engine module
)
pushd backend
if exist build\pyinstaller rmdir /s /q build\pyinstaller
if exist dist-engine rmdir /s /q dist-engine
set "FSH_CONSOLE=--noconsole"
if "%FSH_ENGINE_WINDOWED%"=="0" set "FSH_CONSOLE="
pyinstaller --noconfirm --clean --onedir --contents-directory formshot-engine-files --name formshot-engine-backend --distpath dist-engine --workpath build\pyinstaller --specpath build\pyinstaller --paths "%~dp0backend" --add-data "%~dp0frontend\dist;frontend_dist" --add-data "%~dp0mcp;mcp" --add-data "%~dp0backend\app\characterpacks;app\characterpacks" --add-data "%~dp0backend\app\form_presets;app\form_presets" --add-data "%~dp0THIRD-PARTY-NOTICES.txt;." --collect-submodules app --collect-submodules uvicorn --collect-submodules mcp.server --collect-submodules mcp.shared --collect-submodules httpx %FSH_COLLECT% --hidden-import app.agent.router --hidden-import app.agent.terminal --hidden-import app.agent.claude_code --hidden-import urllib.request --hidden-import winpty %FSH_CONSOLE% "%~dp0backend\formshot_engine.py" || ( popd & exit /b 1 )
popd
backend\dist-engine\formshot-engine-backend\formshot-engine-backend.exe --selfcheck || exit /b 1
if not exist src-tauri\binaries mkdir src-tauri\binaries
copy /y backend\dist-engine\formshot-engine-backend\formshot-engine-backend.exe "src-tauri\binaries\formshot-engine-backend-%TRIPLE%.exe" >nul || exit /b 1
if exist src-tauri\binaries\formshot-engine-files rmdir /s /q src-tauri\binaries\formshot-engine-files
xcopy /e /i /q /y backend\dist-engine\formshot-engine-backend\formshot-engine-files src-tauri\binaries\formshot-engine-files >nul || exit /b 1
echo [formshot] sidecar ready: src-tauri\binaries\formshot-engine-backend-%TRIPLE%.exe, its files in src-tauri\binaries\formshot-engine-files
exit /b 0
:desktop
if not exist src-tauri\tauri.conf.json ( echo [formshot] src-tauri\tauri.conf.json is missing; the desktop shell is not there yet & exit /b 1 )
if /i "%SUB%"=="build" goto desktopbuild
if "%SUB%"=="" goto desktopdev
if /i "%SUB%"=="dev" goto desktopdev
goto usage
:desktopdev
set "TRIPLE=%FSH_TARGET%"
if not defined TRIPLE for /f "tokens=2" %%T in ('rustc -vV 2^>nul ^| findstr /b "host:"') do set "TRIPLE=%%T"
if not defined TRIPLE ( echo [formshot] rustc not found; run formshot install-desktop & exit /b 1 )
if not exist "src-tauri\binaries\formshot-engine-backend-%TRIPLE%.exe" ( call "%~f0" freeze || exit /b 1 )
call frontend\node_modules\.bin\tauri dev %3 %4 %5 %6 %7 %8 %9
exit /b %errorlevel%
:desktopbuild
call "%~f0" build || exit /b 1
call "%~f0" freeze || exit /b 1
if not exist src-tauri\icons\icon.icns ( if exist assets\app-icon\formshot-256.png ( call frontend\node_modules\.bin\tauri icon assets\app-icon\formshot-256.png -o src-tauri\icons ) else ( echo [formshot] assets\app-icon\formshot-256.png is not there yet; tauri uses what src-tauri\icons holds ) )
call frontend\node_modules\.bin\tauri build %3 %4 %5 %6 %7 %8 %9
if errorlevel 1 exit /b 1
echo [formshot] bundles are in src-tauri\target\release\bundle
exit /b 0
:app
call build_app.bat %2 %3 %4 %5 %6 %7 %8 %9
exit /b %errorlevel%
:doctor
set "FAIL=0"
set /p FSHVERSION=<VERSION
echo [formshot] doctor - FormShot %FSHVERSION% on windows
set "NODEOK=0"
where node >nul 2>nul && node -e "const [m,n]=process.versions.node.split('.').map(Number);process.exit((m===20&&n>=19)||(m===22&&n>=12)||m>=23?0:1)" && set "NODEOK=1"
if "%NODEOK%"=="1" ( for /f "delims=" %%V in ('node -v') do echo   ok     node %%V ) else ( echo   FAIL   node - Node 20.19+ or 22.12+ is required & set "FAIL=1" )
where npm >nul 2>nul && ( echo   ok     npm ) || ( echo   FAIL   npm - install npm & set "FAIL=1" )
set "PYOK=0"
where python >nul 2>nul && python -c "import sys; raise SystemExit(0 if sys.version_info >= (3, 12) else 1)" && set "PYOK=1"
if "%PYOK%"=="1" ( for /f "tokens=2" %%V in ('python -V 2^>^&1') do echo   ok     python %%V ) else ( echo   FAIL   python - Python 3.12+ is required & set "FAIL=1" )
where cargo >nul 2>nul && ( for /f "tokens=2" %%V in ('cargo --version') do echo   ok     cargo %%V ) || ( echo   FAIL   cargo - the engine needs https://rustup.rs & set "FAIL=1" )
set "PINNED="
for /f "tokens=2 delims==" %%C in ('findstr /b "channel" rust-toolchain.toml') do set "PINNED=%%~C"
set "PINNED=%PINNED: =%"
set "PINNED=%PINNED:"=%"
where rustup >nul 2>nul && ( rustup toolchain list | findstr /b /c:"%PINNED%-" >nul && ( echo   ok     toolchain %PINNED% ) || ( echo   warn   toolchain %PINNED% - not installed ^(pinned in rust-toolchain.toml^), run formshot install ) ) || ( echo   warn   toolchain %PINNED% - rustup not found )
where wasm-bindgen >nul 2>nul && ( echo   ok     wasm-bindgen ) || ( echo   warn   wasm-bindgen - run formshot install )
if exist backend\venv\Scripts\activate.bat ( echo   ok     backend venv ) else ( echo   warn   backend venv - run formshot install )
if exist frontend\node_modules ( echo   ok     frontend node_modules ) else ( echo   warn   frontend deps - run formshot install )
if exist native\target\release\formshot-engine.exe ( echo   ok     formshot-engine built ) else ( echo   warn   formshot-engine - not built, run formshot engine build )
if exist frontend\src\engine\pkg\fsh_wasm_bg.wasm ( echo   ok     browser engine ) else ( echo   warn   browser engine - not built, run formshot engine wasm )
set "I18N=0"
if "%PYOK%"=="1" python -I setup\i18n.py check >nul 2>nul && set "I18N=1"
if "%I18N%"=="1" ( echo   ok     interface translations complete ) else ( echo   warn   interface translations - run formshot i18n check; every table should cover strings.json )
set "FRONTPORT=%FSH_FRONTEND_PORT%"
if not defined FRONTPORT set "FRONTPORT=5300"
set "PREVPORT=%FSH_PREVIEW_PORT%"
if not defined PREVPORT set "PREVPORT=5301"
set "SVCPORT=%FSH_PORT%"
if not defined SVCPORT set "SVCPORT=8300"
for %%P in (%FRONTPORT% %PREVPORT% %SVCPORT%) do ( netstat -an | findstr /r /c:":%%P .*LISTENING" >nul && ( echo   warn   port %%P - already in use ) || ( echo   ok     port %%P free ) )
if "%FAIL%"=="0" ( echo [formshot] ready ) else ( echo [formshot] fix the FAIL lines above )
exit /b %FAIL%
:mcp
if exist backend\venv\Scripts\python.exe goto mcpengine
if /i "%~2"=="--check" ( echo [formshot] backend venv missing, run formshot install 1>&2 & exit /b 1 )
python -I mcp\server.py
exit /b %errorlevel%
:mcpengine
cd backend
venv\Scripts\python.exe formshot_engine.py run mcp %2 %3 %4
exit /b %errorlevel%
:script
python setup\script.py %2 %3 %4 %5 %6 %7 %8 %9
exit /b %errorlevel%
:cad
set "FETCH=app.cad_fetch"
goto fetch
:oidn
set "FETCH=app.oidn_fetch"
:fetch
set "PY=python"
if exist backend\venv\Scripts\python.exe set "PY=%~dp0backend\venv\Scripts\python.exe"
pushd backend
"%PY%" -m %FETCH% %2 %3 %4 %5 %6 %7 %8 %9
set "FETCHRC=%errorlevel%"
popd
exit /b %FETCHRC%
:i18n
python -I setup\i18n.py %2 %3 %4 %5 %6 %7 %8 %9
exit /b %errorlevel%
:agents
python -I setup\agents.py %2 %3 %4 %5 %6 %7 %8 %9
exit /b %errorlevel%
:notices
set "PY=python"
if exist backend\venv\Scripts\python.exe set "PY=backend\venv\Scripts\python.exe"
"%PY%" setup\notices.py %2 %3 %4 %5 %6 %7 %8 %9
exit /b %errorlevel%
:clean
for %%D in (frontend\dist frontend\src\engine\pkg backend\build backend\dist-engine src-tauri\target src-tauri\gen native\target) do if exist "%%D" rmdir /s /q "%%D"
if exist backend for /d /r backend %%D in (__pycache__) do if exist "%%D" rmdir /s /q "%%D"
if exist src-tauri\binaries del /q src-tauri\binaries\formshot-engine-backend-* 2>nul
if /i "%SUB%"=="--all" for %%D in (frontend\node_modules backend\venv) do if exist "%%D" rmdir /s /q "%%D"
echo [formshot] clean
exit /b 0
:usage
echo usage: formshot [command]
echo   boot ^| install ^| install-desktop ^| backend ^| frontend ^| build ^| serve ^| freeze
echo   engine [build^|check^|wasm] ^| render IN OUT [flags] ^| cli [args] ^| desktop dev^|build ^| app [flags]
echo   cad [fetch^|status] ^| oidn [fetch^|status] ^| run mcp [--check] ^| i18n extract^|check ^| agents sync^|check^|install ^| notices [--check] ^| doctor ^| clean [--all] ^| help
:end
endlocal
