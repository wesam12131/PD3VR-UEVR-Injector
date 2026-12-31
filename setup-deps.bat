@echo off
setlocal
rem Downloads every UEVR-QuadView dependency, including the private UESDK
rem at the exact commit this repo pins, then configures the build folder.
rem GitHub sign-in is handled by Git itself; nothing is stored in this file.
cd /d "%~dp0"

where git >nul 2>nul
if errorlevel 1 (
  echo [setup] Git is not installed. Get it from https://git-scm.com
  goto :fail
)

echo [setup] 1/4 Public submodules: glm, spdlog, imgui
git -c core.longpaths=true submodule update --init --recursive -- dependencies/submodules/glm dependencies/submodules/spdlog dependencies/submodules/imgui
if errorlevel 1 goto :fail

echo.
echo [setup] 2/4 Checking your access to the private UESDK
echo         If a GitHub sign-in window opens, use the account linked to Epic Games.
git ls-remote https://github.com/joeyhodge/UESDK.git HEAD >nul
if errorlevel 1 (
  echo.
  echo [setup] GitHub refused access to UESDK. Check these:
  echo   - the GitHub account you signed in with is linked at epicgames.com
  echo   - you accepted the EpicGames organization invite on GitHub
  echo   - this page opens in your browser: https://github.com/joeyhodge/UESDK
  echo   - Windows Credential Manager has no old github.com login from another account
  goto :fail
)

echo.
echo [setup] 3/4 Downloading UESDK
git -c core.longpaths=true submodule update --init --recursive -- dependencies/submodules/UESDK
if errorlevel 1 goto :fail

set "WANT="
set "HAVE="
for /f "tokens=3" %%A in ('git ls-tree HEAD dependencies/submodules/UESDK') do set "WANT=%%A"
for /f %%A in ('git -C dependencies/submodules/UESDK rev-parse HEAD') do set "HAVE=%%A"
echo [setup] UESDK pinned: %WANT%
echo [setup] UESDK here:   %HAVE%
if not "%WANT%"=="%HAVE%" (
  echo [setup] UESDK is not at the pinned commit.
  goto :fail
)

echo.
echo [setup] 4/4 Configuring CMake, which downloads the remaining libraries
set "CMAKE="
where cmake >nul 2>nul
if not errorlevel 1 set "CMAKE=cmake"
if not defined CMAKE call :find_vs_cmake "%ProgramFiles%\Microsoft Visual Studio"
if not defined CMAKE call :find_vs_cmake "%ProgramFiles(x86)%\Microsoft Visual Studio"
if not defined CMAKE (
  echo [setup] CMake was not found. Install Visual Studio 2022 with
  echo         "Desktop development with C++", then run this again.
  goto :fail
)
"%CMAKE%" -S . -B build -G "Visual Studio 17 2022" -A x64 -DCMAKE_BUILD_TYPE=Release
if errorlevel 1 (
  echo [setup] The submodules are fine, but CMake failed. Copy the first error above.
  goto :fail
)

echo.
echo [setup] DONE. Run build-dll.bat to build UEVRBackend.dll
pause
exit /b 0

:find_vs_cmake
if not exist "%~1\" exit /b 0
for /d %%V in ("%~1\*") do for /d %%E in ("%%~V\*") do call :try_cmake "%%~E"
exit /b 0

:try_cmake
if defined CMAKE exit /b 0
if exist "%~1\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe" set "CMAKE=%~1\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe"
exit /b 0

:fail
echo.
echo [setup] STOPPED. See the message above.
pause
exit /b 1
