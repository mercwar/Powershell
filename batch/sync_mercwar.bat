@echo off
setlocal EnableExtensions EnableDelayedExpansion
title MERCWAR // COMPLETE GITHUB REPOSITORY MIRROR

set "GH_OWNER=mercwar"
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
echo ACCOUNT     : %GH_OWNER%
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

gh auth status >nul 2>&1
if errorlevel 1 (
    echo.
    echo ERROR: Not authenticated. Run: gh auth login
    goto END
)

if not exist "%DEST%" mkdir "%DEST%"

if not exist "%DEST%" (
    echo ERROR: Cannot access destination %DEST%.
    goto END
)

REM GET ALL OWNED REPOSITORIES
REM GH HANDLES API PAGINATION

echo.
echo [GITHUB] Retrieving repository inventory...

if exist "%LIST%" del /q "%LIST%"

gh repo list %GH_OWNER% --limit 1000 --json name --jq ".[].name" > "%LIST%"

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
set "REPO_DIR=%DEST%\%REPO%"

echo.
echo ============================================================
echo REPOSITORY %TOTAL%: %REPO%
echo ============================================================

if exist "%REPO_DIR%\.git" goto UPDATE

if exist "%REPO_DIR%" (
    echo [SKIPPED] Folder exists but is not a Git repository.
    set /a FAILED+=1
    exit /b
)

echo [CLONING] %GH_OWNER%/%REPO%

git -c core.protectNTFS=false -c core.longpaths=true clone "https://github.com/%GH_OWNER%/%REPO%.git" "%REPO_DIR%"
if not errorlevel 1 (
    git -C "%REPO_DIR%" config core.protectNTFS false
    git -C "%REPO_DIR%" config core.longpaths true
    echo [SUCCESS] CLONED %REPO%
    set /a CLONED+=1
    exit /b
)

REM Clone succeeded if .git exists; recover valid files without re-downloading
if not exist "%REPO_DIR%\.git" (
    echo [FAILED] CLONE %REPO%
    set /a FAILED+=1
    exit /b
)

git -C "%REPO_DIR%" config core.protectNTFS false
git -C "%REPO_DIR%" config core.longpaths true

git -C "%REPO_DIR%" checkout -f -- . >nul 2>&1
if not errorlevel 1 (
    echo [SUCCESS] CLONED %REPO%
    set /a CLONED+=1
    exit /b
)

echo [WARN] Partial checkout issue in %REPO%; checking out compatible files...
set "SKIPPED_FILES=0"
for /f "delims=" %%F in ('git -C "%REPO_DIR%" ls-files') do (
    git -C "%REPO_DIR%" checkout -f -- "%%F" >nul 2>&1
    if errorlevel 1 (
        set /a SKIPPED_FILES+=1
        echo [SKIP FILE] %%F
    )
)

echo [SUCCESS] CLONED WITH WARNINGS %REPO% (skipped: !SKIPPED_FILES!)
set /a CLONED+=1
exit /b

:UPDATE

echo [UPDATE] %REPO%

git -C "%REPO_DIR%" config core.protectNTFS false
git -C "%REPO_DIR%" config core.longpaths true
git -C "%REPO_DIR%" fetch --prune origin

if errorlevel 1 (
    echo [FAILED] FETCH %REPO%
    set /a FAILED+=1
    exit /b
)

REM Check if remote has any branches (avoids errors on empty repos)
git -C "%REPO_DIR%" ls-remote --heads origin | findstr /r /c:".*" >nul 2>&1
if errorlevel 1 (
    echo [INFO] Empty remote repository; nothing to pull.
    set /a UPDATED+=1
    exit /b
)

git -C "%REPO_DIR%" pull --ff-only >nul 2>&1
if errorlevel 1 (
    git -C "%REPO_DIR%" reset --hard origin/HEAD >nul 2>&1
    if errorlevel 1 (
        echo [FAILED] UPDATE %REPO%
        set /a FAILED+=1
        exit /b
    )
)

echo [SUCCESS] UPDATED %REPO%
set /a UPDATED+=1
exit /b


:REPORT

echo.
echo ============================================================
echo       MERCWAR // REPOSITORY SYNCHRONIZATION REPORT
echo ============================================================
echo.
echo DISCOVERED / PROCESSED : %TOTAL%
echo NEW REPOSITORIES       : %CLONED%
echo UPDATED REPOSITORIES   : %UPDATED%
echo FAILED REPOSITORIES    : %FAILED%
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