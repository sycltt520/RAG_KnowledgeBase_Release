@echo off
title RAG Knowledge Base
chcp 65001 >nul
cd /d "%~dp0RAGServer"

echo ================================================
echo   RAG Knowledge Base - Starting...
echo ================================================
echo.

echo [1/4] Stopping old processes...
taskkill /F /IM RAGServer.exe >nul 2>&1
taskkill /F /IM fix_proxy.exe >nul 2>&1
timeout /t 1 /nobreak >nul

echo [2/4] Unblocking files...
powershell -Command "Get-ChildItem -Path '.' -Recurse | Unblock-File -ErrorAction SilentlyContinue" >nul 2>&1

echo [3/4] Starting backend...
start "" "RAGServer.exe"
timeout /t 3 /nobreak >nul

echo [4/4] Starting proxy...
start "" "fix_proxy.exe"
timeout /t 2 /nobreak >nul

echo Opening browser...
start http://localhost:8080

echo.
echo ================================================
echo   Open http://localhost:8080 in browser
echo   Default: admin/admin123
echo ================================================
timeout /t 5 /nobreak >nul
exit
