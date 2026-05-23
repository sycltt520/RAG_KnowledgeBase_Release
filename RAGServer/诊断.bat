@echo off
chcp 65001 >nul
title RAG Knowledge Base - Diagnostics
cd /d "%~dp0"

echo ================================================
echo   RAG Knowledge Base - System Diagnostics
echo ================================================
echo.
echo Current directory: %cd%
echo Computer name: %COMPUTERNAME%
echo User: %USERNAME%
echo.

:: ── 1. Check required files ──
echo ── [1] File Checks ──
set MISSING=0
if exist "RAGServer.exe" (echo [OK] RAGServer.exe) else (echo [MISSING] RAGServer.exe & set /a MISSING+=1)
if exist "fix_proxy.exe" (echo [OK] fix_proxy.exe) else (echo [MISSING] fix_proxy.exe & set /a MISSING+=1)
if exist "_internal\" (echo [OK] _internal\ folder) else (echo [MISSING] _internal\ folder - EXE CANNOT RUN WITHOUT THIS & set /a MISSING+=1)
if exist "rag_kb.db" (echo [OK] rag_kb.db) else (echo [MISSING] rag_kb.db - Registration/Login will fail & set /a MISSING+=1)
if exist "chroma_data\" (echo [OK] chroma_data\ folder) else (echo [MISSING] chroma_data\ folder - Q&A may fail & set /a MISSING+=1)
if exist "uploads\" (echo [OK] uploads\ folder) else (echo [MISSING] uploads\ folder - File upload will fail & set /a MISSING+=1)

if %MISSING% gtr 0 (
    echo.
    echo [!] %MISSING% file(s) missing. The zip file was not fully extracted.
    echo     Please extract the ENTIRE zip file, including all subfolders.
    pause
    exit /b 1
)
echo.

:: ── 2. Check file blocking ──
echo ── [2] Windows File Blocking Check ──
set BLOCKED=0
for %%f in (RAGServer.exe fix_proxy.exe) do (
    powershell -Command "try { $zone = Get-Content '%%f:Zone.Identifier' -ErrorAction Stop; Write-Host '[BLOCKED] %%f - has Mark of the Web' } catch { Write-Host '[OK] %%f - not blocked' }" 2>nul
)
echo.

:: ── 3. Check ports ──
echo ── [3] Port Availability ──
set PORT_ISSUE=0
netstat -ano | findstr ":8000 " | findstr "LISTENING" >nul
if %ERRORLEVEL% equ 0 (
    echo [IN USE] Port 8000 - Backend may fail to start
    netstat -ano | findstr ":8000 " | findstr "LISTENING"
    set /a PORT_ISSUE+=1
) else (
    echo [OK] Port 8000 is free
)

netstat -ano | findstr ":8080 " | findstr "LISTENING" >nul
if %ERRORLEVEL% equ 0 (
    echo [IN USE] Port 8080 - Proxy may fail to start
    netstat -ano | findstr ":8080 " | findstr "LISTENING"
    set /a PORT_ISSUE+=1
) else (
    echo [OK] Port 8080 is free
)

if %PORT_ISSUE% gtr 0 (
    echo.
    echo [!] Some ports are in use. Close conflicting programs or change ports.
)
echo.

:: ── 4. Check database ──
echo ── [4] Database Check ──
if exist "rag_kb.db" (
    for %%A in (rag_kb.db) do echo [OK] rag_kb.db size: %%~zA bytes
) else (
    echo [ERROR] Database file not found
)
echo.

:: ── 5. Check _internal folder size ──
echo ── [5] Python Runtime Check ──
if exist "_internal\" (
    for /f "tokens=1,2" %%a in ('powershell -Command "(Get-ChildItem '_internal' -Recurse | Measure-Object -Property Length -Sum).Sum / 1MB"') do (
        echo [OK] _internal\ folder size: ~%%a MB
    )
) else (
    echo [ERROR] _internal\ folder missing
)
echo.

:: ── 6. Try unblocking ──
echo ── [6] Attempting to unblock files... ──
powershell -Command "Get-ChildItem -Path '.' -Recurse | Unblock-File -ErrorAction SilentlyContinue" 2>nul
echo [Done] Unblock attempted. If files were blocked, they should now work.
echo.

:: ── 7. Start server in visible mode for error capture ──
echo ================================================
echo   Starting server in diagnostic mode...
echo   Watch for error messages below.
echo   Press Ctrl+C to stop, or close this window.
echo ================================================
echo.

echo [Step 1] Killing old processes...
taskkill /F /IM RAGServer.exe >nul 2>&1
taskkill /F /IM fix_proxy.exe >nul 2>&1
timeout /t 1 /nobreak >nul

echo [Step 2] Starting RAGServer.exe (watch for errors)...
start "RAGServer-Diag" cmd /c "RAGServer.exe & echo RAGServer exited with code %%ERRORLEVEL%% & pause"
timeout /t 3 /nobreak >nul

echo [Step 3] Starting fix_proxy.exe (watch for errors)...
start "FixProxy-Diag" cmd /c "fix_proxy.exe & echo fix_proxy exited with code %%ERRORLEVEL%% & pause"
timeout /t 2 /nobreak >nul

echo.
echo [Step 4] Opening browser at http://localhost:8080
start http://localhost:8080

echo.
echo ================================================
echo   Diagnostic servers are running.
echo   - Backend:  http://localhost:8000
echo   - Frontend: http://localhost:8080
echo.
echo   If the browser shows an error, check the two
echo   diagnostic windows for specific error messages.
echo ================================================
pause
