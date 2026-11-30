@echo off
setlocal EnableExtensions EnableDelayedExpansion
title MERCWAR // COMPLETE GITHUB REPOSITORY MIRROR

set "USER=mercwar"
set "DEST=C:\Github_mercwar"
set "LIST=%TEMP%\mercwar_all_repos.txt"

set /a TOTAL=0
set /a CLONED=0
set /a UPDATED=0
set /a FAILED=0

echo.
echo ============================================================
echo       MERCWAR // COMPLETE GITHUB REPOSITORY MIRROR
echo ============================================================
echo.
echo ACCOUNT     : %USER%
echo DESTINATION : %DEST%
echo.

REM CHECK REQUIRED TOOLS

where git.exe >nul 2>&1
if errorlevel 1 (
    echo ERROR: Git is missing.
    goto END
)

where gh.exe >nul 2>&1
if errorlevel 1 (
    echo ERROR: Install GitHub CLI from https://cli.github.com/
    goto END
)

REM VERIFY GITHUB AUTHENTICATION

gh auth status
if errorlevel 1 (
    echo.
    echo Run: gh auth login
    goto END
)

if not exist "%DEST%" mkdir "%DEST%"

if not exist "%DEST%" (
    echo ERROR: Cannot access destination.
    goto END
)

REM GET ALL OWNED REPOSITORIES
REM GH HANDLES API PAGINATION

echo.
echo [GITHUB] Retrieving repository inventory...

if exist "%LIST%" del /q "%LIST%"

gh repo list %USER% --limit 1000 --json name --jq ".[].name" > "%LIST%"

if errorlevel 1 (
    echo ERROR: Repository inventory request failed.
    goto END
)

if not exist "%LIST%" (
    echo ERROR: Repository inventory was not created.
    goto END
)

for %%Z in ("%LIST%") do if %%~zZ EQU 0 (
    echo ERROR: Repository inventory is empty.
    goto END
)

echo.
echo [SUCCESS] Repository inventory retrieved.
echo.
echo ============================================================
echo                 STARTING CLONE PROCESS
echo ============================================================

REM PROCESS EACH REPOSITORY

for /f "usebackq delims=" %%R in ("%LIST%") do (
    call :PROCESS "%%R"
)

goto REPORT


:PROCESS

set "REPO=%~1"

if not defined REPO exit /b

set /a TOTAL+=1

echo.
echo ============================================================
echo REPOSITORY !TOTAL!: !REPO!
echo ============================================================

if exist "%DEST%\!REPO!\.git" goto UPDATE

if exist "%DEST%\!REPO!" (
    echo [SKIPPED] Folder exists but is not a Git repository.
    set /a FAILED+=1
    exit /b
)

echo [CLONING] %USER%/!REPO!

gh repo clone "%USER%/!REPO!" "%DEST%\!REPO!"

if errorlevel 1 (
    echo [FAILED] !REPO!
    set /a FAILED+=1
    exit /b
)

echo [SUCCESS] CLONED !REPO!
set /a CLONED+=1
exit /b


:UPDATE

echo [UPDATE] !REPO!

git -C "%DEST%\!REPO!" fetch --prune origin

if errorlevel 1 (
    echo [FAILED] FETCH !REPO!
    set /a FAILED+=1
    exit /b
)

git -C "%DEST%\!REPO!" pull --ff-only

if errorlevel 1 (
    echo [FAILED] UPDATE !REPO!
    set /a FAILED+=1
    exit /b
)

echo [SUCCESS] UPDATED !REPO!
set /a UPDATED+=1
exit /b


:REPORT

echo.
echo ============================================================
echo       MERCWAR // REPOSITORY SYNCHRONIZATION REPORT
echo ============================================================
echo.
echo DISCOVERED / PROCESSED : !TOTAL!
echo NEW REPOSITORIES       : !CLONED!
echo UPDATED REPOSITORIES   : !UPDATED!
echo FAILED REPOSITORIES    : !FAILED!
echo.
echo DESTINATION:
echo %DEST%
echo.
echo ============================================================

:END

if exist "%LIST%" del /q "%LIST%" >nul 2>&1

echo.
pause
exit /b
