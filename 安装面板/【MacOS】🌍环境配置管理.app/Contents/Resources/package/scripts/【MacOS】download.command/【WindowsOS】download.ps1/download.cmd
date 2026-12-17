@echo off
rem Jobs download - keep the caller's working directory and arguments.
setlocal DisableDelayedExpansion
set "jobs_script="
set "jobs_count=0"
for %%F in ("%~dp0*.ps1") do (
    if exist "%%~fF" if not exist "%%~fF\" (
        set /a jobs_count+=1 >nul
        set "jobs_script=%%~fF"
    )
)
if not "%jobs_count%"=="1" goto missing_script
set "jobs_engine=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "jobs_engine=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%jobs_engine%" goto missing_engine
"%jobs_engine%" -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "%jobs_script%" %*
set "jobs_result=%errorlevel%"
endlocal & exit /b %jobs_result%
:missing_script
>&2 echo Expected exactly one PowerShell implementation beside download.cmd.
endlocal & exit /b 1
:missing_engine
>&2 echo Windows PowerShell was not found at the system location.
endlocal & exit /b 1
