@echo off
setlocal EnableExtensions
cd /d "%~dp0"

set "ACTION=%~1"
if "%ACTION%"=="" goto :usage
if /i "%ACTION%"=="-h" goto :usage
if /i "%ACTION%"=="--help" goto :usage
if /i "%ACTION%"=="help" goto :usage

set "ARCH=%~2"
if "%ARCH%"=="" set "ARCH=64"

if /i "%ACTION%"=="deps" goto :action_ok
if /i "%ACTION%"=="build" goto :action_ok
if /i "%ACTION%"=="run" goto :action_ok
if /i "%ACTION%"=="clean" goto :action_ok
echo error: unknown action: %ACTION%
goto :usage

:action_ok
if /i "%ARCH%"=="all" goto :all
set "MSYS_FLAG="
if /i "%ARCH%"=="32" set "MSYS_FLAG=-mingw32"
if /i "%ARCH%"=="64" set "MSYS_FLAG=-mingw64"
if /i "%ARCH%"=="arm64" set "MSYS_FLAG=-clangarm64"
if not defined MSYS_FLAG goto :bad_arch
goto :run_one

:all
if /i "%ACTION%"=="run" (
    echo error: "run all" is not supported
    exit /b 1
)
call "%~f0" %ACTION% 32
if errorlevel 1 exit /b %ERRORLEVEL%
call "%~f0" %ACTION% 64
if errorlevel 1 exit /b %ERRORLEVEL%
call "%~f0" %ACTION% arm64
if errorlevel 1 exit /b %ERRORLEVEL%
exit /b 0

:run_one
call :find_msys2
if errorlevel 1 exit /b 1
set "MSYS2_SHELL=%MSYS2_ROOT%\msys2_shell.cmd"
set "MSYS2_CMD=bash msys2.sh %ACTION%"
call "%MSYS2_SHELL%" %MSYS_FLAG% -defterm -here -no-start -c "%MSYS2_CMD%"
exit /b %ERRORLEVEL%

:find_msys2
if defined MSYS2_ROOT if exist "%MSYS2_ROOT%\msys2_shell.cmd" goto :root_ok
if exist "C:\msys64\msys2_shell.cmd" (
    set "MSYS2_ROOT=C:\msys64"
    goto :root_ok
)
if exist "%ProgramFiles%\msys64\msys2_shell.cmd" (
    set "MSYS2_ROOT=%ProgramFiles%\msys64"
    goto :root_ok
)
if exist "%ProgramFiles%\MSYS2\msys2_shell.cmd" (
    set "MSYS2_ROOT=%ProgramFiles%\MSYS2"
    goto :root_ok
)
if exist "%LOCALAPPDATA%\Programs\msys64\msys2_shell.cmd" (
    set "MSYS2_ROOT=%LOCALAPPDATA%\Programs\msys64"
    goto :root_ok
)
for /f "delims=" %%I in ('where msys2_shell.cmd 2^>nul') do (
    set "MSYS2_ROOT=%%~dpI"
    goto :root_ok
)
echo error: msys2_shell.cmd not found.
echo Set MSYS2_ROOT to the MSYS2 installation directory.
exit /b 1

:root_ok
if "%MSYS2_ROOT:~-1%"=="\" set "MSYS2_ROOT=%MSYS2_ROOT:~0,-1%"
exit /b 0

:bad_arch
echo error: unknown architecture: %ARCH%
goto :usage

:usage
echo Usage: windows-stuff\msys2.cmd action [arch]
echo.
echo Actions: deps, build, run, clean
echo Arch:    32, 64 (default), arm64, all
echo.
echo Examples:
echo   windows-stuff\msys2.cmd build 64
echo   windows-stuff\msys2.cmd run arm64
echo   windows-stuff\msys2.cmd build all
exit /b 1
