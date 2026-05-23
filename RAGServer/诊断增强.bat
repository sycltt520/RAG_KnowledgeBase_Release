@echo off
chcp 65001 >nul
title RAG Knowledge Base - Advanced Diagnostics
cd /d "%~dp0"

echo ================================================
echo   RAG Knowledge Base - Advanced Diagnostics
echo ================================================
echo.
echo Time: %date% %time%
echo Computer: %COMPUTERNAME%
echo User: %USERNAME%
echo Directory: %cd%
echo.

:: ── 1. OS Version Check ──
echo [1/8] System Information
ver
echo.

:: ── 2. Check for VC++ Redistributable ──
echo [2/8] VC++ Redistributable Check
set VCFOUND=0
reg query "HKLM\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64" /v Version 2>nul
if %ERRORLEVEL% equ 0 (
    for /f "tokens=3" %%a in ('reg query "HKLM\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64" /v Version 2^>nul ^| findstr "Version"') do (
        echo [OK] VC++ Redistributable found: %%a
        set VCFOUND=1
    )
)
if %VCFOUND% equ 0 (
    reg query "HKLM\SOFTWARE\WOW6432Node\Microsoft\VisualStudio\14.0\VC\Runtimes\x64" /v Version 2>nul
    if %ERRORLEVEL% equ 0 (
        for /f "tokens=3" %%a in ('reg query "HKLM\SOFTWARE\WOW6432Node\Microsoft\VisualStudio\14.0\VC\Runtimes\x64" /v Version 2^>nul ^| findstr "Version"') do (
            echo [OK] VC++ Redistributable found: %%a
            set VCFOUND=1
        )
    )
)
if %VCFOUND% equ 0 (
    echo [WARNING] VC++ Redistributable NOT FOUND - The EXE may crash on startup!
    echo   Download: https://aka.ms/vs/17/release/vc_redist.x64.exe
)
echo.

:: ── 3. File check ──
echo [3/8] Required Files Check
set MISSING=0
if exist "RAGServer.exe" (echo [OK] RAGServer.exe) else (echo [MISSING] RAGServer.exe & set /a MISSING+=1)
if exist "fix_proxy.exe" (echo [OK] fix_proxy.exe) else (echo [MISSING] fix_proxy.exe & set /a MISSING+=1)
if exist "_internal\" (echo [OK] _internal\ folder) else (echo [MISSING] _internal\ folder & set /a MISSING+=1)
if exist "rag_kb.db" (echo [OK] rag_kb.db) else (echo [MISSING] rag_kb.db & set /a MISSING+=1)
if exist "chroma_data\" (echo [OK] chroma_data\ folder) else (echo [MISSING] chroma_data\ folder & set /a MISSING+=1)
if %MISSING% gtr 0 (
    echo [!] %MISSING% file(s) missing - ZIP was NOT fully extracted!
    pause
    exit /b 1
)
echo.

:: ── 4. Check file blocking (Mark of the Web) ──
echo [4/8] Windows File Blocking Check
set BLOCKED=0
for %%f in (RAGServer.exe fix_proxy.exe) do (
    if exist "%%f:Zone.Identifier" (
        echo [BLOCKED] %%f - has Mark of the Web
        set /a BLOCKED+=1
    ) else (
        echo [OK] %%f - not blocked
    )
)
if %BLOCKED% gtr 0 (
    echo [!] Files are blocked by Windows. Running unblock...
    powershell -Command "Get-ChildItem -Path '.' -Recurse | Unblock-File -ErrorAction SilentlyContinue" 2>nul
    echo [Done] Retrying check...
    for %%f in (RAGServer.exe fix_proxy.exe) do (
        if exist "%%f:Zone.Identifier" (
            echo [STILL BLOCKED] %%f - Manual unlock needed: Right-click file ^> Properties ^> Unblock
        ) else (
            echo [OK] %%f - unblocked successfully
        )
    )
)
echo.

:: ── 5. Port check ──
echo [5/8] Port Availability Check
set PORT_ISSUE=0
netstat -ano | findstr ":8000 " | findstr "LISTENING" >nul
if %ERRORLEVEL% equ 0 (
    echo [IN USE] Port 8000
    netstat -ano | findstr ":8000 " | findstr "LISTENING"
    set /a PORT_ISSUE+=1
) else (echo [OK] Port 8000 is free)

netstat -ano | findstr ":8080 " | findstr "LISTENING" >nul
if %ERRORLEVEL% equ 0 (
    echo [IN USE] Port 8080
    netstat -ano | findstr ":8080 " | findstr "LISTENING"
    set /a PORT_ISSUE+=1
) else (echo [OK] Port 8080 is free)

if %PORT_ISSUE% gtr 0 (
    echo [!] %PORT_ISSUE% port(s) in use - services may fail to start
)
echo.

:: ── 6. Database write test ──
echo [6/8] Database Write Permission Test
if exist "rag_kb.db" (
    python -c "import sqlite3; conn=sqlite3.connect('rag_kb.db'); conn.execute('CREATE TABLE IF NOT EXISTS __diag_write_test__ (id INTEGER)'); conn.execute('INSERT INTO __diag_write_test__ VALUES (1)'); conn.execute('DROP TABLE __diag_write_test__'); conn.close(); print('WRITE_OK')" 2>nul
    if %ERRORLEVEL% equ 0 (
        echo [OK] Database is writable
    ) else (
        echo [FAIL] Database write test failed with Python
        echo   Trying alternate method...
        echo test > rag_kb_write_test.tmp 2>nul
        if exist rag_kb_write_test.tmp (
            del rag_kb_write_test.tmp
            echo [OK] Directory is writable, but Python SQLite check failed
            echo   This suggests _sqlite3.pyd or python3.dll is missing/broken
        ) else (
            echo [FAIL] Directory is NOT writable!
            echo   Move the folder to Desktop or Documents and try again.
        )
    )
) else (
    echo [SKIP] rag_kb.db not found
)
echo.

:: ── 7. Anti-virus check ──
echo [7/8] Anti-virus Interference Check
echo   Checking if Windows Defender is active...
powershell -Command "$p = Get-MpComputerStatus; Write-Host '  Defender enabled:' $p.AntivirusEnabled; Write-Host '  Real-time protection:' $p.RealTimeProtectionEnabled" 2>nul
echo.
echo   NOTE: Most AV software (360, Tencent, Huorong, Defender) will flag
echo   unsigned PyInstaller EXEs as threats. Add this folder to AV whitelist!
echo.

:: ── 8. Start and test ──
echo [8/8] Starting Services for Live Test
echo   Killing old processes...
taskkill /F /IM RAGServer.exe >nul 2>&1
taskkill /F /IM fix_proxy.exe >nul 2>&1
timeout /t 1 /nobreak >nul

echo   Starting RAGServer.exe...
start "RAGServer-Diag" cmd /c "RAGServer.exe 2>&1 | findstr /i error"
timeout /t 4 /nobreak >nul

echo   Checking if backend is listening on port 8000...
netstat -ano | findstr ":8000 " | findstr "LISTENING" >nul
if %ERRORLEVEL% equ 0 (
    echo [OK] Backend is listening on port 8000
) else (
    echo [FAIL] Backend did NOT start! Most likely causes:
    echo   1. Anti-virus blocked/quarantined the EXE
    echo   2. Missing VC++ Redistributable
    echo   3. _internal folder is incomplete or corrupted
)

echo   Starting fix_proxy.exe...
start "FixProxy-Diag" cmd /c "fix_proxy.exe 2>&1 | findstr /i error"
timeout /t 2 /nobreak >nul

netstat -ano | findstr ":8080 " | findstr "LISTENING" >nul
if %ERRORLEVEL% equ 0 (
    echo [OK] Proxy is listening on port 8080
) else (
    echo [FAIL] Proxy did NOT start!
)

echo.
echo ================================================
echo   DIAGNOSIS COMPLETE
echo ================================================
echo.
echo   If backend is running (port 8000 OK):
echo   - Registration should work through proxy at http://localhost:8080
echo   - Test accounts: admin/admin123, student/student123
echo.
echo   If backend failed to start:
echo   - DISABLE or whitelist in anti-virus FIRST
echo   - Install VC++ Redistributable: https://aka.ms/vs/17/release/vc_redist.x64.exe
echo   - Move entire folder to Desktop
echo   - Re-extract ZIP after right-click ^> Properties ^> Unblock
echo.
echo   If backend runs but registration still fails:
echo   - Check the RAGServer.exe console window for error messages
echo   - The most common cause is database write permission
echo   - Move the folder to Desktop or Documents
echo ================================================
pause
