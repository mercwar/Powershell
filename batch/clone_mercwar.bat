@echo off
setlocal EnableExtensions EnableDelayedExpansion
title MERCWAR // COMPLETE GITHUB REPOSITORY MIRROR

set "GH_USER=mercwar"
set "DEST=E:\Github"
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
echo ACCOUNT     : %GH_USER%
echo DESTINATION : %DEST%
echo.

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

gh auth status >nul 2>&1
if errorlevel 1 (
    echo ERROR: Not authenticated. Run: gh auth login
    goto END
)

if not exist "%DEST%" mkdir "%DEST%"
if not exist "%DEST%" (
    echo ERROR: Cannot access destination %DEST%.
    goto END
)

echo [GITHUB] Retrieving repository inventory...
if exist "%LIST%" del /q "%LIST%"
gh repo list %GH_USER% --limit 1000 --json name --jq ".[].name" > "%LIST%"

if errorlevel 1 (
    echo ERROR: Repository inventory request failed.
    goto END
)

for %%Z in ("%LIST%") do if %%~zZ EQU 0 (
    echo ERROR: Repository inventory is empty.
    goto END
)

echo [SUCCESS] Repository inventory retrieved.
echo.
echo ============================================================
echo                 STARTING CLONE PROCESS
echo ============================================================

for /f "usebackq delims=" %%R in ("%LIST%") do (
    call :PROCESS "%%R"
)

goto REPORT


:PROCESS
set "REPO=%~1"
if not defined REPO exit /b

set /a TOTAL+=1
set "REPO_DIR=%DEST%\!REPO!"
set "REPO_URL=https://github.com/%GH_USER%/!REPO!.git"

echo.
echo ============================================================
echo REPOSITORY !TOTAL!: !REPO!
echo ============================================================

if exist "!REPO_DIR!\.git" goto UPDATE

if exist "!REPO_DIR!" (
    echo [SKIPPED] Folder exists but is not a Git repository.
    set /a FAILED+=1
    exit /b
)

echo [CLONING] !REPO_URL!

git -c core.protectNTFS=false -c core.longpaths=true clone "!REPO_URL!" "!REPO_DIR!"
if not errorlevel 1 (
    git -C "!REPO_DIR!" config core.protectNTFS false
    git -C "!REPO_DIR!" config core.longpaths true
    echo [SUCCESS] CLONED !REPO!
    set /a CLONED+=1
    exit /b
)

REM If .git exists, objects were downloaded; check out safe files in place
if not exist "!REPO_DIR!\.git" (
    if exist "!REPO_DIR!" rmdir /s /q "!REPO_DIR!" >nul 2>&1
    git -c core.protectNTFS=false -c core.longpaths=true clone --no-checkout "!REPO_URL!" "!REPO_DIR!"
    if errorlevel 1 (
        echo [FAILED] CLONE !REPO!
        set /a FAILED+=1
        exit /b
    )
)

git -C "!REPO_DIR!" config core.protectNTFS false
git -C "!REPO_DIR!" config core.longpaths true

git -C "!REPO_DIR!" rev-parse --verify HEAD >nul 2>&1
if errorlevel 1 (
    echo [SUCCESS] CLONED EMPTY REPO !REPO!
    set /a CLONED+=1
    exit /b
)

echo [WARN] Partial checkout fallback for !REPO!; checking out compatible files...
set "SKIPPED_FILES=0"
for /f "delims=" %%F in ('git -C "!REPO_DIR!" ls-files') do (
    set "FILEPATH=%%F"
    call :CHECK_SAFE_PATH "!FILEPATH!" IS_SAFE
    if "!IS_SAFE!"=="1" (
        git -C "!REPO_DIR!" checkout -f -- "%%F" >nul 2>&1
        if errorlevel 1 (
            set /a SKIPPED_FILES+=1
            echo [SKIP FILE] %%F
        )
    ) else (
        set /a SKIPPED_FILES+=1
        echo [SKIP FILE - UNSAFE WINDOWS PATH] %%F
    )
)

echo [SUCCESS] CLONED !REPO! (skipped files: !SKIPPED_FILES!)
set /a CLONED+=1
exit /b


:CHECK_SAFE_PATH
set "P=%~1"
set "%~2=1"

REM Reject reserved Windows characters
for %%C in (: * ? " ^< ^> ^| ) do (
    if not "!P:%%C=!"=="!P!" (
        set "%~2=0"
        exit /b
    )
)

REM Reject path segments ending with a space or period
set "REM_PATH=!P:/=\!"
:PATH_SEG_LOOP
for /f "tokens=1* delims=\" %%A in ("!REM_PATH!") do (
    set "SEG=%%A"
    set "REM_PATH=%%B"
    if defined SEG (
        set "LAST_CHAR=!SEG:~-1!"
        if "!LAST_CHAR!"==" " (
            set "%~2=0"
            exit /b
        )
        if "!LAST_CHAR!"=="." (
            set "%~2=0"
            exit /b
        )
    )
    if defined REM_PATH goto PATH_SEG_LOOP
)
exit /b


:UPDATE
echo [UPDATE] !REPO!

git -C "!REPO_DIR!" config core.protectNTFS false
git -C "!REPO_DIR!" config core.longpaths true
git -C "!REPO_DIR!" fetch --prune origin
if errorlevel 1 (
    echo [FAILED] FETCH !REPO!
    set /a FAILED+=1
    exit /b
)

git -C "!REPO_DIR!" show-ref --heads >nul 2>&1
if errorlevel 1 (
    echo [INFO] Repository has no branches yet; skipping pull.
    set /a UPDATED+=1
    exit /b
)

git -C "!REPO_DIR!" pull --ff-only >nul 2>&1
if errorlevel 1 (
    git -C "!REPO_DIR!" reset --hard origin/HEAD >nul 2>&1
    if errorlevel 1 (
        echo [FAILED] UPDATE !REPO!
        set /a FAILED+=1
        exit /b
    )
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
echo DESTINATION: %DEST%
echo ============================================================

:END
if exist "%LIST%" del /q "%LIST%" >nul 2>&1
echo.
pause
exit /b