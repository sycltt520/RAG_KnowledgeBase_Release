@echo off
title RAG Knowledge Base - Starting...
chcp 65001 >nul
cd /d "%~dp0RAGServer"

echo ================================================
echo   RAG Knowledge Base System
echo ================================================
echo.

echo [1/4] Stopping old processes...
taskkill /F /IM RAGServer.exe >nul 2>&1
taskkill /F /IM fix_proxy.exe >nul 2>&1
timeout /t 1 /nobreak >nul

echo [2/4] Unblocking all files (recursive)...
powershell -Command "Get-ChildItem -Path '.' -Recurse | Unblock-File -ErrorAction SilentlyContinue" >nul 2>&1

if not exist "RAGServer.exe" (
    echo [ERROR] RAGServer.exe not found in %cd%
    echo Please make sure you extracted the ENTIRE zip file, including all subfolders.
    pause
    exit /b 1
)
if not exist "_internal\" (
    echo [ERROR] _internal\ folder not found!
    echo The _internal folder is REQUIRED - it contains Python and all dependencies.
    echo Please re-extract the FULL zip file.
    pause
    exit /b 1
)

echo [OK] All required files present

echo [3/4] Starting backend service (port 8000)...
start "RAGServer" "RAGServer.exe"
timeout /t 5 /nobreak >nul

echo [4/4] Opening browser...
start http://localhost:8000

echo.
echo ================================================
echo   Browser opening at http://localhost:8000
echo.
echo   NOTE: The old 8080 proxy has been disabled because it serves an older UI.
echo   Please use http://localhost:8000 for the fixed version.
echo.
echo   Default accounts:
echo   Admin:   admin / admin123
echo   Student: student / student123
echo   Teacher: teacher / teacher123
echo ================================================
timeout /t 5 /nobreak >nul
exit
