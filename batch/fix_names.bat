@echo off
setlocal EnableExtensions EnableDelayedExpansion
title MERCWAR // PUSH RENAMED ROBO-KNIGHT-DEMOS TO E:\GITHUB

set "GH_USER=mercwar"
set "DEST=E:\github"

echo.
echo ============================================================
echo       MERCWAR // PUSH RENAMED ROBO-KNIGHT-DEMOS
echo ============================================================
echo.

where git.exe >nul 2>&1 || (echo ERROR: Git not found. & pause & exit /b 1)
where gh.exe >nul 2>&1 || (echo ERROR: GitHub CLI ^(gh^) not found. & pause & exit /b 1)
where powershell.exe >nul 2>&1 || (echo ERROR: PowerShell not found. & pause & exit /b 1)
gh auth status >nul 2>&1 || (echo ERROR: Run gh auth login first. & pause & exit /b 1)
gh auth setup-git >nul 2>&1

if not exist "E:\" (
    echo ERROR: Drive E: is not available.
    pause
    exit /b 1
)

if not exist "%DEST%" mkdir "%DEST%"

set "ROBO_URL=https://github.com/%GH_USER%/Robo-Knight-Demos.git"
set "ROBO_WORK=%DEST%\_fix_Robo-Knight-Demos"
set "ROBO_FINAL=%DEST%\Robo-Knight-Demos"

if exist "%ROBO_WORK%" rmdir /s /q "%ROBO_WORK%" >nul 2>&1

echo [1/4] Cloning %GH_USER%/Robo-Knight-Demos ^(no-checkout^)...
git clone --no-checkout -c core.protectNTFS=false -c core.longpaths=true "%ROBO_URL%" "%ROBO_WORK%"
if errorlevel 1 (
    echo [FAILED] Could not clone Robo-Knight-Demos.
    goto CLEANUP
)

git -C "%ROBO_WORK%" config core.protectNTFS false
git -C "%ROBO_WORK%" config core.longpaths true
git -C "%ROBO_WORK%" read-tree HEAD

echo [2/4] Renaming paths in index and pushing to GitHub first...
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command ^
  "$repo = '%ROBO_WORK%';" ^
  "$lines = git -C $repo ls-files -s;" ^
  "$changed = 0;" ^
  "foreach ($line in $lines) {" ^
  "  if ($line -match '^(\d+)\s+([0-9a-f]{40})\s+(\d+)\t(.+)$') {" ^
  "    $mode = $matches[1]; $sha = $matches[2]; $stage = $matches[3]; $oldPath = $matches[4];" ^
  "    $parts = $oldPath -split '/';" ^
  "    $cleanParts = foreach ($p in $parts) { $p.TrimEnd(' ', '.') };" ^
  "    $newPath = ($cleanParts -join '/');" ^
  "    if ($newPath -ne $oldPath -and -not [string]::IsNullOrWhiteSpace($newPath)) {" ^
  "      git -C $repo rm --cached --ignore-unmatch -- $oldPath | Out-Null;" ^
  "      git -C $repo update-index --add --cacheinfo \"$mode,$sha,$newPath\" | Out-Null;" ^
  "      Write-Host \"Renamed: $oldPath -> $newPath\";" ^
  "      $changed++;" ^
  "    }" ^
  "  }" ^
  "};" ^
  "if ($changed -gt 0) {" ^
  "  git -C $repo commit -m 'Fix invalid Windows paths in Robo-Knight-Demos';" ^
  "  git -C $repo push;" ^
  "  if ($LASTEXITCODE -ne 0) { exit 2 }" ^
  "  exit 0" ^
  "} else {" ^
  "  Write-Host 'No invalid path segments found.';" ^
  "  exit 0" ^
  "}"

if errorlevel 2 (
    echo [FAILED] Could not push renamed paths to GitHub.
    goto CLEANUP
)
if errorlevel 1 (
    echo [FAILED] Index rewrite failed for Robo-Knight-Demos.
    goto CLEANUP
)

echo [3/4] Checking out renamed files locally...
git -C "%ROBO_WORK%" checkout -f HEAD
if errorlevel 1 (
    echo [FAILED] Checkout failed after renaming paths.
    goto CLEANUP
)

echo [4/4] Saving repo to %ROBO_FINAL%...
if exist "%ROBO_FINAL%" rmdir /s /q "%ROBO_FINAL%" >nul 2>&1
move /y "%ROBO_WORK%" "%ROBO_FINAL%" >nul
if errorlevel 1 (
    echo [FAILED] Could not move %ROBO_WORK% to %ROBO_FINAL%.
    goto CLEANUP
)

echo [OK] Pushed to GitHub and saved to %ROBO_FINAL%.

:CLEANUP
if exist "%ROBO_WORK%" rmdir /s /q "%ROBO_WORK%" >nul 2>&1
echo.
echo ============================================================
echo       ALL DONE
echo ============================================================
pause
exit /b 0