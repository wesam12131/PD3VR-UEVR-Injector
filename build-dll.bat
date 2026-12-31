@echo off
setlocal
rem Incremental Release build of UEVRBackend.dll (output: build\bin\uevr).
rem
rem Usage:
rem   build-dll.bat                 build only
rem   build-dll.bat "D:\path\uevr"  build, then copy the dll and pdb there
rem
rem Files compiled at once: 2 by default, to keep RAM use down.
rem   set UEVR_JOBS=1 first if you still run out, or 4+ if you have RAM to spare.
rem
rem The build folder is configured automatically if needed.
rem Build output is also saved to build\build-log.txt.
rem Set UEVR_NOPAUSE=1 to skip the pause at the end.

cd /d "%~dp0"

rem --- run the build in a nested call so the window stays open at the end ---
if defined UEVR_BUILD_INNER goto :start
set "UEVR_BUILD_INNER=1"
call "%CD%\%~nx0" %*
set "RESULT=%errorlevel%"
echo.
if not defined UEVR_NOPAUSE pause
exit /b %RESULT%

:start

rem --- locate cmake: PATH first, then the copy that ships with Visual Studio ---
set "CMAKE=cmake"
where cmake >nul 2>nul
if not errorlevel 1 goto :have_cmake

set "CMAKE="
call :find_vs_cmake "%ProgramFiles%\Microsoft Visual Studio"
if defined CMAKE goto :have_cmake
call :find_vs_cmake "%ProgramFiles(x86)%\Microsoft Visual Studio"
if defined CMAKE goto :have_cmake

echo [build] cmake was not found on PATH or in Visual Studio.
exit /b 1

:find_vs_cmake
if not exist "%~1\" exit /b 0
for /d %%V in ("%~1\*") do for /d %%E in ("%%~V\*") do call :try_cmake "%%~E"
exit /b 0

:try_cmake
if defined CMAKE exit /b 0
if exist "%~1\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe" (
  set "CMAKE=%~1\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe"
)
exit /b 0

:have_cmake
if not exist "build\CMakeCache.txt" (
  echo [build] build folder is not configured yet, configuring it now...
  "%CMAKE%" -S . -B build -G "Visual Studio 17 2022" -A x64 -DCMAKE_BUILD_TYPE=Release
  if errorlevel 1 (
    echo [build] CMake configure FAILED. The first error above is the useful one.
    exit /b 1
  )
)

if not defined UEVR_JOBS set "UEVR_JOBS=2"
rem One project at a time, UEVR_JOBS files at a time. A bare --parallel combined
rem with the project's /MP flag can start up to cores x cores compilers.
echo [build] cmake --build build --config Release --target uevr, %UEVR_JOBS% file(s) at once
"%CMAKE%" --build build --config Release --target uevr --parallel 1 -- /p:CL_MPCount=%UEVR_JOBS% /fl "/flp:logfile=%CD%\build\build-log.txt;verbosity=minimal"
if errorlevel 1 (
  echo [build] FAILED
  exit /b 1
)

set "DLL=build\bin\uevr\UEVRBackend.dll"
if not exist "%DLL%" (
  echo [build] %DLL% was not produced.
  exit /b 1
)

for %%F in ("%DLL%") do echo [build] OK  %%~fF  %%~zF bytes  %%~tF

if "%~1"=="" exit /b 0

if not exist "%~1\" (
  echo [build] deploy folder "%~1" does not exist.
  exit /b 1
)

copy /y "%DLL%" "%~1\" >nul
if errorlevel 1 (
  echo [build] could not copy the dll; is the game still running?
  exit /b 1
)
if exist "build\bin\uevr\UEVRBackend.pdb" copy /y "build\bin\uevr\UEVRBackend.pdb" "%~1\" >nul
echo [build] copied to %~1
exit /b 0
