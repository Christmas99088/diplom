@echo off
title Установка зависимостей Автосервис
echo ============================================================
echo   УСТАНОВКА ЗАВИСИМОСТЕЙ ДЛЯ АВТОСЕРВИСА
echo ============================================================
echo.
echo Проверка Python...
python --version >nul 2>&1
if errorlevel 1 (
    echo ❌ Python не найден! Установите Python 3.8+
    pause
    exit /b
)
echo ✅ Python найден
echo.
echo Установка зависимостей...
python install_dependencies.py
echo.
echo ============================================================
echo Для запуска приложения:
echo 1. Запустите сервер: python server\main.py
echo 2. Запустите клиент: python main.py
echo ============================================================
pause