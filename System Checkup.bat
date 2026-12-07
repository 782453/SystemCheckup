@echo off
SETLOCAL ENABLEDELAYEDEXPANSION
color 0F
set ver=6.2.1
set "std=cls & mode con: cols=120 lines=30 & color 0F"
title System Checkup v%ver%
:: Real Desktop path - follows OneDrive Desktop redirection
for /f "usebackq delims=" %%D in (`powershell -NoProfile -Command "[Environment]::GetFolderPath('Desktop')"`) do set "DESKTOP=%%D"
if not defined DESKTOP set "DESKTOP=%USERPROFILE%\Desktop"
:check_Permissions
mode con: cols=85 lines=5
Call :Color C "Administrative permissions is required:"
Call :Color 9 " Detecting permissions..."
echo.
timeout /t 1 /nobreak >nul
net session >nul 2>&1
if %errorLevel% == 0 (
    Call :Color C "                               Success: "
    Call :Color 9 "Administrative permissions confirmed."
    echo.
    timeout /t 1 /nobreak >nul
    Call :Color C "                               Welcome: "
    Call :Color 9 "%username%"
    echo.
    timeout /t 3 /nobreak >nul
    if not exist "%APPDATA%\Microsoft\Windows\NlsData0414.bin" (
    cls
    Call :Color 9 "Could not find data bin file."
    echo.
    timeout /t 1 /nobreak >nul
    goto :register
)
goto :login
) else (
    Call :Color C "                               Failure: "
    Call :Color 9 "Current permissions inadequate."
    echo.
    Call :Color C "Press any key to restart this program as "
    Call :Color 9 "Administrator"
    pause>nul
    echo.
    powershell -Command "Start-Process '%~0' -Verb RunAs"
    exit /b
)
exit
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:login
cls & color 0F & mode con: cols=85 lines=5
set stat=0
if not defined failed_attempts set failed_attempts=0

set "datafile=%APPDATA%\Microsoft\Windows\NlsData0414.bin"
:: Check for persistent lockout
for /f "tokens=2 delims==" %%A in ('findstr /c:"LockoutUntil=" "%datafile%" 2^>nul') do set "lockout_until=%%A"
if defined lockout_until (
    for /f "tokens=*" %%T in ('powershell.exe -Command "[DateTimeOffset]::UtcNow.ToUnixTimeSeconds()"') do set "now=%%T"
    if !lockout_until! GTR !now! (
        set /a remaining=lockout_until-now
        cls
        Call :Color 9 "Account locked. Try again in"
        Call :Color C " !remaining! seconds."
        echo.
        timeout /t 5 /nobreak >nul
        set "lockout_until="
        goto :login
    ) else (
        :: Lockout expired, clean it up
        powershell.exe -Command "(Get-Content '%datafile%') -notmatch '^LockoutUntil=' | Set-Content '%datafile%'"
        set "lockout_until="
    )
)
set "pscmd=powershell.exe -Command "$inputPass = read-host 'Enter password to continue' -AsSecureString ; $BSTR=[System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($inputPass); [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($BSTR)""

set "password="
setlocal disabledelayedexpansion
for /f "tokens=*" %%a in ('%pscmd%') do set "password=%%a"
endlocal & set "password=%password%"

:: Handle special commands before hashing
if "%password%"=="exit" exit
if "%password%"=="reset_pass" goto :reset_password
if "%password%"=="help" goto :help

:: Read stored salt
for /f "tokens=2 delims==" %%A in ('findstr /c:"PasswordSalt=" "%datafile%"') do set "pass_salt=%%A"
set "pass_salt=%pass_salt: =%"

:: Hash salt+input using $env: variables
for /f "tokens=*" %%H in ('powershell.exe -Command "[BitConverter]::ToString((New-Object System.Security.Cryptography.SHA256Managed).ComputeHash([System.Text.Encoding]::UTF8.GetBytes($env:pass_salt+$env:password))).Replace('-','').ToLower()"') do set password_hash=%%H

:: Compare with stored hash
for /f "tokens=2 delims==" %%A in ('findstr /c:"Password=" "%datafile%"') do set "stored_hash=%%A"
set "stored_hash=%stored_hash: =%"

if "%password_hash%"=="%stored_hash%" (
    cls
    set failed_attempts=0
    call :Log "LOGIN - User %username% logged in successfully"
    goto :startup_summary
)

:: Wrong password
set /a failed_attempts+=1
Call :Color 9 "Wrong password. Attempt"
Call :Color C " %failed_attempts% of 3."
call :check_lockout
timeout /t 2 /nobreak >nul
goto :login

:check_lockout
if %failed_attempts% LSS 3 goto :eof
echo.
call :Log "LOCKOUT - Too many failed attempts by %username%"
Call :Color 9 "Too many failed attempts."
Call :Color C " Locking system for 30 seconds..."
for /f "tokens=*" %%T in ('powershell.exe -Command "[DateTimeOffset]::UtcNow.AddSeconds(30).ToUnixTimeSeconds()"') do set "lockout_until=%%T"
powershell.exe -Command "(Get-Content '%datafile%') -notmatch '^LockoutUntil=' | Set-Content '%datafile%'"
>>"%datafile%" echo LockoutUntil=%lockout_until%
timeout /t 30 /nobreak >nul
set failed_attempts=0
powershell.exe -Command "(Get-Content '%datafile%') -notmatch '^LockoutUntil=' | Set-Content '%datafile%'"
goto :eof

:help
cls
%std%
mode con: cols=70 lines=12
echo ======================================================================
echo                         Command List
echo ======================================================================
echo.
echo    exit             - Exit the program.
echo    reset_pass       - Reset your password using a security question.
echo.
echo    Tip: Type 'admin' from the main menu for advanced options.
echo.
echo ======================================================================
pause >nul
if %stat%==1 goto :main
goto :login

:reset_password
cls
mode con: cols=54 lines=12
echo ======================================================
echo                  Password Reset
echo ======================================================
echo.

set "datafile=%APPDATA%\Microsoft\Windows\NlsData0414.bin"

for /f "tokens=2 delims==" %%A in ('findstr /c:"SecurityQuestion=" "%datafile%"') do set sec_question=%%A
echo %sec_question%

set "pscmd4=powershell.exe -Command "$inputSec = read-host 'Enter the answer (Case Sensitive)' -AsSecureString ; $BSTR=[System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($inputSec); [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($BSTR)""

set "sec_answer="
setlocal disabledelayedexpansion
for /f "tokens=*" %%a in ('%pscmd4%') do set "sec_answer=%%a"
endlocal & set "sec_answer=%sec_answer%"

:: Read stored answer salt
for /f "tokens=2 delims==" %%A in ('findstr /c:"SecurityAnswerSalt=" "%datafile%"') do set "ans_salt=%%A"
set "ans_salt=%ans_salt: =%"

:: Hash salt+answer
for /f "tokens=*" %%H in ('powershell.exe -Command "[BitConverter]::ToString((New-Object System.Security.Cryptography.SHA256Managed).ComputeHash([System.Text.Encoding]::UTF8.GetBytes($env:ans_salt+$env:sec_answer))).Replace('-','').ToLower().Trim()"') do set answer_hash=%%H

:: Read and compare stored answer hash
for /f "tokens=2 delims==" %%A in ('findstr /c:"SecurityAnswer=" "%datafile%"') do set "stored_answer=%%A"
set "stored_answer=%stored_answer: =%"

if "%answer_hash%"=="%stored_answer%" (
    echo Security answer verified.
    set failed_attempts=0
    goto :register
)

echo Incorrect answer.
set /a failed_attempts+=1
call :check_lockout
timeout /t 2 /nobreak >nul
goto :login

:register
mode con: cols=60 lines=15
cls
echo ============================================================
echo                  Register New Password
echo ============================================================ 
echo.

set "pscmd1=powershell.exe -Command "$inputPass = read-host 'Enter a new Password' -AsSecureString ; $BSTR=[System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($inputPass); [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($BSTR)""
set "pscmd2=powershell.exe -Command "$inputPass = read-host 'Confirm Password' -AsSecureString ; $BSTR=[System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($inputPass); [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($BSTR)""
set "pscmd3=powershell.exe -Command "$inputSec = read-host 'Enter the answer (Case Sensitive)' -AsSecureString ; $BSTR=[System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($inputSec); [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($BSTR)""

:: Capture passwords with ! protection
set "new=" & set "new1="
setlocal disabledelayedexpansion
for /f "tokens=*" %%a in ('%pscmd1%') do set "new=%%a"
endlocal & set "new=%new%"

setlocal disabledelayedexpansion
for /f "tokens=*" %%a in ('%pscmd2%') do set "new1=%%a"
endlocal & set "new1=%new1%"

if not "%new%"=="%new1%" (
    cls
    echo Passwords do not match.
    timeout /t 2 /nobreak >nul
    goto :register
)
if not defined new (
    cls
    echo Password cannot be empty.
    timeout /t 2 /nobreak >nul
    goto :register
)

echo Enter a security question:
set /p sec_question=

set "sec_answer="
setlocal disabledelayedexpansion
for /f "tokens=*" %%a in ('%pscmd3%') do set "sec_answer=%%a"
endlocal & set "sec_answer=%sec_answer%"

:: Generate a unique random salt for password
for /f "tokens=*" %%S in ('powershell.exe -Command "$rng=New-Object System.Security.Cryptography.RNGCryptoServiceProvider;$b=New-Object byte[] 32;$rng.GetBytes($b);[BitConverter]::ToString($b).Replace('-','').ToLower()"') do set "pass_salt=%%S"

:: Generate a unique random salt for security answer
for /f "tokens=*" %%S in ('powershell.exe -Command "$rng=New-Object System.Security.Cryptography.RNGCryptoServiceProvider;$b=New-Object byte[] 32;$rng.GetBytes($b);[BitConverter]::ToString($b).Replace('-','').ToLower()"') do set "ans_salt=%%S"

:: Hash salt+password and salt+answer using $env: variables
for /f "tokens=*" %%H in ('powershell.exe -Command "[BitConverter]::ToString((New-Object System.Security.Cryptography.SHA256Managed).ComputeHash([System.Text.Encoding]::UTF8.GetBytes($env:pass_salt+$env:new))).Replace('-','').ToLower()"') do set hashed_pass=%%H
for /f "tokens=*" %%H in ('powershell.exe -Command "[BitConverter]::ToString((New-Object System.Security.Cryptography.SHA256Managed).ComputeHash([System.Text.Encoding]::UTF8.GetBytes($env:ans_salt+$env:sec_answer))).Replace('-','').ToLower()"') do set hashed_answer=%%H

:: Save to file
set "datafile=%APPDATA%\Microsoft\Windows\NlsData0414.bin"
echo Password=%hashed_pass%> "%datafile%"
echo PasswordSalt=%pass_salt%>> "%datafile%"
echo SecurityQuestion=%sec_question%>> "%datafile%"
echo SecurityAnswer=%hashed_answer%>> "%datafile%"
echo SecurityAnswerSalt=%ans_salt%>> "%datafile%"

cls
echo Registration complete.
timeout /t 2 /nobreak >nul
goto :login

:::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:startup_summary
cls & color 0F & mode con: cols=80 lines=20
echo ================================================================
echo                 System Checkup v%ver%
echo                   Welcome, %username%
echo ================================================================
echo.

:: Disk space - all drives
echo         Drives:
for /f "tokens=*" %%D in ('powershell.exe -Command ^
    "Get-PSDrive -PSProvider FileSystem | ForEach-Object { $_.Name + ': ' + [math]::Round($_.Free/1GB,1) + ' GB free of ' + [math]::Round(($_.Free+$_.Used)/1GB,1) + ' GB' }"') do echo              %%D
echo.

:: RAM usage
for /f "tokens=1,2 delims=;" %%A in ('powershell.exe -Command ^
    "$os=Get-CimInstance Win32_OperatingSystem;[math]::Round($os.FreePhysicalMemory/1MB,1).ToString()+';'+[math]::Round($os.TotalVisibleMemorySize/1MB,1).ToString()"') do set "ram_free=%%A" & set "ram_total=%%B"

:: CPU usage
for /f "tokens=*" %%C in ('powershell.exe -Command ^
    "(Get-CimInstance Win32_Processor).LoadPercentage"') do set "cpu_load=%%C"

:: Last login from log
for /f "tokens=*" %%L in ('powershell.exe -Command ^
    "try { (Get-Content '%DESKTOP%\SystemCheckup_Log.txt' | Select-String 'LOGIN' | Select-Object -Last 2 | Select-Object -First 1) -replace '^\[|\].*$','' } catch { 'No previous login found' }"') do set "last_login=%%L"

echo         RAM: %ram_free% GB free of %ram_total% GB
echo         CPU Load: %cpu_load%%%
echo.
echo         Last login: %last_login%
echo.
echo ================================================================
echo   Press any key to continue to the main menu...
echo ================================================================
pause >nul
goto :main
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:main
set stat=1
mode con: cols=120 lines=34
set menu_num=Default
cls
color 3
Call :Color A "================================================================================================================"
echo. 
Call :Color B "                                                Select Diagnostic Tool"
echo.
Call :Color A "================================================================================================================"
echo.
Call :Color C " 00. " & Call :Color B "Quick junk cleanup                                 " & Call :Color A "|| " & Call :Color C "08. " & Call :Color B "Battery energy report"
echo.
Call :Color C "     Run a quick temp file cleanup                      " & Call :Color A "|| " & Call :Color C "    Check battery health and status"
echo.
Call :Color C " 01. " & Call :Color B "System file checker (sfc)                          " & Call :Color A "|| " & Call :Color C "09. " & Call :Color B "Fix Windows Explorer high CPU usage"
echo.
Call :Color C "     Repair missing or corrupted system files           " & Call :Color A "|| " & Call :Color C "    Editing registry files"
echo.
Call :Color C " 02. " & Call :Color B "Reset Network Settings                             " & Call :Color A "|| " & Call :Color C "10. " & Call :Color B "Winget upgrade"
echo.
Call :Color C "     Fixes Wi-Fi & network issues                       " & Call :Color A "|| " & Call :Color C "    Checks and installs apps newest versions"
echo.
Call :Color C " 03. " & Call :Color B "Check for drive integrity (chkdsk)                 " & Call :Color A "|| " & Call :Color C "11. " & Call :Color B "Full system diagnostic tools"
echo.
Call :Color C "     Checks file integrity of your hard disk            " & Call :Color A "|| " & Call :Color C "    Run all diagnostic tools"
echo.
Call :Color C " 04. " & Call :Color B "Clean temp folder and DiskCleanup                  " & Call :Color A "|| " & Call :Color C "12. " & Call :Color B "Wifi Passwords"
echo.
Call :Color C "     Deleting junk / temp files                         " & Call :Color A "|| " & Call :Color C "    Passwords for previous logged on Wifi"
echo.
Call :Color C " 05. " & Call :Color B "Fix corrupted Drive (dism)                         " & Call :Color A "|| " & Call :Color C "13. " & Call :Color B "Memory Diagnostic tool"
echo.
Call :Color C "     Will try to find and fix corrupted files           " & Call :Color A "|| " & Call :Color C "    Check for memory problems (Blue screen of death)"
echo.
Call :Color C " 06. " & Call :Color B "Restart PC into BIOS                               " & Call :Color A "|| " & Call :Color C "14. " & Call :Color B "Clean Boot"
echo.
Call :Color C "     Enter BIOS                                         " & Call :Color A "|| " & Call :Color C "    Clean pc boot for further problems diagnostics"
echo.
Call :Color 9 "****************************************************************************************************************"
echo.
Call :Color B "                                        07. Full corruption fix & Cleanup"
echo.
Call :Color 9 "****************************************************************************************************************"
echo.
::::
Call :Color C " 15. " & Call :Color B "View System Info                                   " & Call :Color A "|| " & Call :Color C "20. " & Call :Color B "Clear Pending Restart Flag"
echo.
Call :Color C "     Display detailed PC hardware specs                 " & Call :Color A "|| " & Call :Color C "    Fixes stuck 'restart required' loops"
echo.
Call :Color C " 16. " & Call :Color B "Check Internet Speed                               " & Call :Color A "|| " & Call :Color C "21. " & Call :Color B "Optimize RAM Usage"
echo.
Call :Color C "     Test download & upload speeds                      " & Call :Color A "|| " & Call :Color C "    Clears unused memory for speed"
echo.
Call :Color C " 17. " & Call :Color B "Check Windows Version                              " & Call :Color A "|| " & Call :Color C "22. " & Call :Color B "Broken Shortcut Cleaner"
echo.
Call :Color C "     Show Windows version & build number                " & Call :Color A "|| " & Call :Color C "    Scans and removes broken .lnk shortcuts"
echo.
Call :Color C " 18. " & Call :Color B "Reset Windows Updates                              " & Call :Color A "|| " &:: Call :Color C "23. " & Call :Color B "NULL"
echo.
Call :Color C "     Fix Windows Update errors                          " & Call :Color A "|| " &:: Call :Color C "    NULL"
echo.
Call :Color C " 19. " & Call :Color B "Toggle Unnecessary Services                        " & Call :Color A "|| " &:: Call :Color C "24. " & Call :Color B "NULL"
echo.
Call :Color C "     Disable or re-enable background services           " & Call :Color A "|| " &:: Call :Color C "    NULL"
echo.
::::
Call :Color A "----------------------------------------------------------------------------------------------------------------"
echo.
Call :Color C ">> "
set /p menu_num=""
if not defined menu_num goto :main
if "%menu_num%"=="help" goto :help
if "%menu_num%"=="back" set stat=0 & goto :login
if "%menu_num%"=="exit" exit
if "%menu_num%"=="admin" goto :admin_menu

echo(%menu_num%|findstr /r "[^0-9]">nul
if not errorlevel 1 goto :main
set "menu_raw=%menu_num%"
set "menu_num="
for /f "tokens=* delims=0" %%N in ("%menu_raw%") do set "menu_num=%%N"
if not defined menu_num set "menu_num=0"
if not "%menu_num:~2%"=="" goto :main
if %menu_num% GTR 22 goto :main
goto :%menu_num%
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:0
%std%
echo ============================================================
echo                    Quick Cleanup
echo ============================================================
echo.
echo  This tool will:
echo    - Delete junk files across 50 locations
echo    - Kill and restart Windows Explorer
echo    - Run Disk Cleanup (cleanmgr)
echo.
echo  Continue? (y/n)
echo ============================================================
set "confirm=" & set /p confirm="> "
if /i not "%confirm%"=="y" goto :main
call :Log "TOOL 00 - Quick cleanup started"
call :do_cleanup
start explorer.exe
echo Quick cleanup completed. Press any key to return to menu.
call :Log "TOOL 00 - Quick cleanup completed"
pause >nul
goto :main
:1
%std%
echo ============================================================
echo                 System File Checker
echo ============================================================
echo.
echo  This tool will:
echo    - Scan all protected Windows system files
echo    - Repair corrupted or missing files automatically
echo    - May take 10-30 minutes to complete
echo.
echo  Continue? (y/n)
echo ============================================================
set "confirm=" & set /p confirm="> "
if /i not "%confirm%"=="y" goto :main
call :Log "TOOL 01 - SFC scan started"
sfc /scannow
call :Log "TOOL 01 - SFC scan completed"
pause>nul & goto :main
:2
%std%
echo ============================================================
echo                   Network Reset
echo ============================================================
echo.
echo  This tool will:
echo    - Reset IP stack and Winsock
echo    - Release and renew IP address
echo    - Flush DNS cache
echo.
echo  NOTE: Your internet connection will drop briefly.
echo  A restart is needed to finish the reset.
echo.
echo  Continue? (y/n)
echo ============================================================
set "confirm=" & set /p confirm="> "
if /i not "%confirm%"=="y" goto :main
call :Log "TOOL 02 - Network reset started"
echo Resetting network settings...
netsh int ip reset
netsh winsock reset
ipconfig /release
ipconfig /renew
ipconfig /flushdns
echo Network settings reset.
echo Restart your PC to finish the reset.
call :Log "TOOL 02 - Network reset completed"
pause >nul
goto :main
:3
%std%
echo ============================================================
echo                Drive Integrity Check
echo ============================================================
echo.
echo  This tool will:
echo    - Run CHKDSK with full scan on selected drive(s)
echo    - Fix file system errors
echo    - Restart the system when finished
echo.
echo  NOTE: This will RESTART your PC.
echo.
echo  Continue? (y/n)
echo ============================================================
set "confirm=" & set /p confirm="> "
if /i not "%confirm%"=="y" goto :main
call :get_drive
call :Log "TOOL 03 - CHKDSK started on drive %drive%"
call :do_chkdsk
echo CHKDSK finished. Press any key to restart the system.
call :Log "TOOL 03 - CHKDSK completed, system restarting"
pause>nul & shutdown -r -t 2 & exit
:4
cls & mode con: cols=85 lines=30 & color 0F
echo ============================================================
echo                    Disk Cleanup
echo ============================================================
echo.
echo  This tool will:
echo    - Delete all files in the Temp folder
echo    - Run Windows Disk Cleanup (cleanmgr)
echo.
echo  Continue? (y/n)
echo ============================================================
set "confirm=" & set /p confirm="> "
if /i not "%confirm%"=="y" goto :main
call :Log "TOOL 04 - Temp cleanup started"
echo Clearing temp folder and running Disk Cleanup...
if exist "%Temp%" (del /f /s /q "%Temp%\*.*" >nul 2>&1 & rmdir /s /q "%Temp%" >nul 2>&1 & md "%Temp%" >nul 2>&1)
cleanmgr /sagerun:99
call :Log "TOOL 04 - Temp cleanup completed"
pause >nul
goto :main
:5
%std%
echo ============================================================
echo                    DISM Repair
echo ============================================================
echo.
echo  This tool will:
echo    - Scan and repair the Windows system image
echo    - May take 15-30 minutes to complete
echo    - Restart the system when finished
echo.
echo  NOTE: This will RESTART your PC.
echo.
echo  Continue? (y/n)
echo ============================================================
set "confirm=" & set /p confirm="> "
if /i not "%confirm%"=="y" goto :main
call :Log "TOOL 05 - DISM repair started"
dism /online /cleanup-image /restorehealth
call :Log "TOOL 05 - DISM completed, system restarting"
pause>nul
shutdown -r -t 5
exit
:6
%std%
echo ============================================================
echo                  Restart to BIOS
echo ============================================================
echo.
echo  This tool will:
echo    - Immediately restart your PC into BIOS/UEFI
echo    - Save all work before continuing
echo.
echo  NOTE: This will RESTART your PC immediately.
echo.
echo  Continue? (y/n)
echo ============================================================
set "confirm=" & set /p confirm="> "
if /i not "%confirm%"=="y" goto :main
echo.
shutdown /r /fw /f /t 0
exit /b
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:7
%std%
echo ============================================================
echo              Full Corruption Fix ^& Cleanup
echo ============================================================
echo.
echo  This tool will run the following in order:
echo.
echo    1. Create a restore point
echo    2. Optional - Apply Explorer CPU registry fix
echo    3. Update all apps via winget
echo    4. Scan and remove broken shortcuts
echo    5. Full 50-step junk cleanup
echo    6. Flush DNS
echo    7. DISM image repair
echo    8. SFC system file scan and repair
echo    9. Remove superseded Windows components
echo   10. CHKDSK on selected drive(s)
echo   11. Restart the system
echo.
echo  WARNING: This process is long and will RESTART your PC.
echo  Estimated time: 30-90 minutes depending on drive size.
echo.
echo  Continue? (y/n)
echo ============================================================
set "confirm=" & set /p confirm="> "
if /i not "%confirm%"=="y" goto :main
call :Log "TOOL 07 - Full fix started"
call :get_drive
call :do_restore_point
if errorlevel 1 (
    echo Restore point creation failed. Aborting...
    pause
    goto :main
)
set "edit=" & set /p edit="Edit Registry file? (y/n): "
if /i "%edit%"=="y" call :do_cpu_fix
echo Updating installed programs...
winget upgrade --all --silent --accept-source-agreements --accept-package-agreements --include-unknown
winget upgrade --all --silent --accept-source-agreements --accept-package-agreements --include-unknown
echo Update completed
echo.
call :do_shortcut_clean
call :do_cleanup
call :Log "TOOL 07 - Full fix completed, system restarting"
call :do_full_repair
exit
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:8
%std%
call :Log "TOOL 08 - Battery/energy report started"
echo Generating reports... this may take up to 60 seconds.
echo.

:: Generate energy report
echo [1/2] Running energy efficiency report...
powercfg /energy /output "%DESKTOP%\energy-report.html" >nul 2>&1
if exist "%DESKTOP%\energy-report.html" (
    echo       Done. Opening report...
    start "" "%DESKTOP%\energy-report.html"
) else (
    echo       Energy report could not be generated on this device.
)
echo.
pause>nul

:: Generate battery report
echo [2/2] Running battery health report...
powercfg /batteryreport /output "%DESKTOP%\battery-report.html" >nul 2>&1
if exist "%DESKTOP%\battery-report.html" (
    echo       Done. Opening report...
    start "" "%DESKTOP%\battery-report.html"
) else (
    echo       Battery report not available - this device may not have a battery.
)
echo.
call :Log "TOOL 08 - Battery/energy report completed"
pause>nul
goto :main
:9
%std%
echo ============================================================
echo            Fix Windows Explorer High CPU
echo ============================================================
echo.
echo  This tool will:
echo    - Apply a registry fix
echo    - Disable input app preloading
echo    - Disable Windows Dashboard preloading
echo.
echo  Continue? (y/n)
echo ============================================================
set "confirm=" & set /p confirm="> "
if /i not "%confirm%"=="y" goto :main
call :Log "TOOL 09 - Explorer CPU fix started"
call :do_cpu_fix
call :Log "TOOL 09 - Explorer CPU fix completed"
pause>nul
goto :main
:10
%std%
echo ============================================================
echo                   Winget Upgrade
echo ============================================================
echo.
echo  This tool will:
echo    - Check all installed apps for updates
echo    - Automatically install available updates
echo    - May take several minutes depending on pending updates
echo.
echo  Continue? (y/n)
echo ============================================================
set "confirm=" & set /p confirm="> "
if /i not "%confirm%"=="y" goto :main
call :Log "TOOL 10 - Winget upgrade started"
winget upgrade --all --silent --accept-source-agreements --accept-package-agreements --include-unknown
winget upgrade --all --silent --accept-source-agreements --accept-package-agreements --include-unknown
call :Log "TOOL 10 - Winget upgrade completed"
pause>nul & goto :main
:11
%std%
echo ============================================================
echo               Full System Diagnostic
echo ============================================================
echo.
echo  This tool will run the following in order:
echo.
echo    1. Create a restore point
echo    2. Flush DNS
echo    3. DISM image repair
echo    4. SFC system file scan and repair
echo    5. Remove superseded Windows components
echo    6. CHKDSK on selected drive(s)
echo    7. Restart the system
echo.
echo  WARNING: This will RESTART your PC when complete.
echo.
echo  Continue? (y/n)
echo ============================================================
set "confirm=" & set /p confirm="> "
if /i not "%confirm%"=="y" goto :main
call :Log "TOOL 11 - Full diagnostic started"
call :get_drive
call :do_restore_point
if errorlevel 1 (
    echo Restore point creation failed. Aborting...
    pause
    goto :main
)
call :Log "TOOL 11 - Full diagnostic completed, system restarting"
call :do_full_repair
exit
:12
set Name=99_Default_99
%std%
netsh wlan show profiles | findstr "User profiles"
echo Select SSID:
set /p Name="> "
if "%Name%"=="back" goto :main
netsh wlan show profiles name="%Name%" key=clear | findstr "Key Content"
if errorlevel 1 (echo Wrong SSID, please try again. & pause>nul & goto :12)
pause>nul
goto :12
:13
%std%
echo Select 'Restart now and check for problems' in the opened Windows 
MdSched
pause>nul
goto :main
:14
%std%
echo ========================================================
echo                    WARNING
echo ========================================================
echo.
echo  This will:
echo    - Remove ALL startup registry entries (backed up first)
echo    - Disable all non-Microsoft scheduled tasks
echo    - Restart the PC
echo.
echo  This is reversible: an undo script is saved in
echo  CleanBoot_Backup on your Desktop.
echo.
echo  Type CONFIRM to proceed or anything else to cancel:
echo ========================================================
set "confirm=" & set /p confirm="> "
if not "%confirm%"=="CONFIRM" (
    echo Cancelled. Returning to menu...
    timeout /t 2 /nobreak >nul
    goto :main
)
call :Log "TOOL 14 - Clean boot initiated by %username%"
set "CB_DIR=%DESKTOP%\CleanBoot_Backup"
:: Refuse to run twice - a second run would overwrite the backup with empty keys
if exist "%CB_DIR%" (
    echo A CleanBoot_Backup folder already exists on your Desktop.
    echo If you already restored, delete the folder, then try again.
    pause
    goto :main
)
call :do_restore_point
if errorlevel 1 (
    echo Restore point creation failed. Aborting...
    pause
    goto :main
)
md "%CB_DIR%"
echo Backing up startup entries...
reg export "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run" "%CB_DIR%\Run_HKLM.reg" /y >nul 2>&1
reg export "HKLM\SOFTWARE\Wow6432Node\Microsoft\Windows\CurrentVersion\Run" "%CB_DIR%\Run_HKLM_32bit.reg" /y >nul 2>&1
reg export "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Run" "%CB_DIR%\Run_HKCU.reg" /y >nul 2>&1
echo Removing startup entries...
reg delete "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run" /va /f >nul 2>&1
reg delete "HKLM\SOFTWARE\Wow6432Node\Microsoft\Windows\CurrentVersion\Run" /va /f >nul 2>&1
reg delete "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Run" /va /f >nul 2>&1
echo Disabling non-Microsoft scheduled tasks...
powershell -NoProfile -Command ^
    "$csv = Join-Path $env:CB_DIR 'disabled_tasks.csv';" ^
    "Get-ScheduledTask | Where-Object { $_.TaskPath -notlike '\Microsoft\*' -and $_.State -ne 'Disabled' } |" ^
    "  ForEach-Object { Disable-ScheduledTask -TaskPath $_.TaskPath -TaskName $_.TaskName -ErrorAction SilentlyContinue | Out-Null; $_ } |" ^
    "  Select-Object TaskPath, TaskName | Export-Csv -LiteralPath $csv -NoTypeInformation"
:: Undo script - re-imports the Run keys and re-enables the tasks
set "rs=%CB_DIR%\Restore_CleanBoot.bat"
> "%rs%" echo @echo off
>>"%rs%" echo cd /d "%%~dp0"
>>"%rs%" echo for %%%%F in (Run_*.reg) do reg import "%%%%F"
>>"%rs%" echo if exist disabled_tasks.csv powershell -NoProfile -Command "Import-Csv '.\disabled_tasks.csv' | ForEach-Object { Enable-ScheduledTask -TaskPath $_.TaskPath -TaskName $_.TaskName | Out-Null }"
>>"%rs%" echo echo Startup entries and scheduled tasks restored. Restart to apply.
>>"%rs%" echo echo You can now delete the CleanBoot_Backup folder.
>>"%rs%" echo pause
:: Repairs to run after the restart, in the clean state
set "runbat=%DESKTOP%\run.bat"
> "%runbat%" echo @echo off
>>"%runbat%" echo dism /online /cleanup-image /restorehealth
>>"%runbat%" echo sfc /scannow
>>"%runbat%" echo cleanmgr /sagerun:99
>>"%runbat%" echo echo Done. Now run your antivirus software.
>>"%runbat%" echo pause
call :Log "TOOL 14 - Clean boot applied, backup saved to %CB_DIR%"
echo.
echo ========================================================
echo  After the restart:
echo   1. Right-click run.bat on your Desktop, Run as administrator.
echo   2. To undo the clean boot, right-click
echo      CleanBoot_Backup\Restore_CleanBoot.bat, Run as administrator.
echo ========================================================
echo  Press any key to restart now...
pause >nul
shutdown -r -t 5
exit
:15
call :Log "TOOL 15 - View System Info initiated by %username%"
cls & mode con: cols=90 lines=20 & color 0F
powershell -NoProfile -Command ^
    "$os = Get-CimInstance Win32_OperatingSystem; $cs = Get-CimInstance Win32_ComputerSystem;" ^
    "'OS:     ' + $os.Caption + ' (build ' + $os.BuildNumber + ')';" ^
    "'Model:  ' + $cs.Manufacturer + ' ' + $cs.Model;" ^
    "'CPU:    ' + (Get-CimInstance Win32_Processor | Select-Object -First 1).Name;" ^
    "'RAM:    ' + [math]::Round($cs.TotalPhysicalMemory / 1GB, 1) + ' GB';" ^
    "Get-CimInstance Win32_VideoController | ForEach-Object { 'GPU:    ' + $_.Name }"
pause>nul
goto :main
:16
%std%
echo Running internet speed test...
echo.
powershell -NoProfile -Command ^
    "$wc = New-Object System.Net.WebClient;" ^
    "try {" ^
    "  $sw = [Diagnostics.Stopwatch]::StartNew();" ^
    "  $data = $wc.DownloadData('https://speed.cloudflare.com/__down?bytes=10000000');" ^
    "  $sw.Stop();" ^
    "  'Download: ' + [math]::Round($data.Length * 8 / 1e6 / $sw.Elapsed.TotalSeconds, 1) + ' Mbps'" ^
    "} catch { 'Download test failed: ' + $_.Exception.Message };" ^
    "try {" ^
    "  $payload = New-Object byte[] 2000000;" ^
    "  $sw = [Diagnostics.Stopwatch]::StartNew();" ^
    "  [void]$wc.UploadData('https://speed.cloudflare.com/__up', $payload);" ^
    "  $sw.Stop();" ^
    "  'Upload:   ' + [math]::Round($payload.Length * 8 / 1e6 / $sw.Elapsed.TotalSeconds, 1) + ' Mbps'" ^
    "} catch { 'Upload test failed: ' + $_.Exception.Message };" ^
    "try {" ^
    "  $p = Test-Connection -ComputerName 1.1.1.1 -Count 3 -ErrorAction Stop;" ^
    "  'Ping:     ' + [math]::Round(($p | Measure-Object -Property ResponseTime -Average).Average, 0) + ' ms'" ^
    "} catch { 'Ping test failed - ICMP may be blocked' }"
echo.
pause >nul
goto :main
:17
%std%
winver
pause>nul
goto :main
:18
%std%
echo ============================================================
echo              Reset Windows Updates
echo ============================================================
echo.
echo  This tool will:
echo    - Stop Windows Update services
echo    - Rename SoftwareDistribution and catroot2 folders
echo    - Restart Windows Update services
echo.
echo  NOTE: Windows will re-download update data on next check.
echo.
echo  Continue? (y/n)
echo ============================================================
set "confirm=" & set /p confirm="> "
if /i not "%confirm%"=="y" goto :main
call :Log "TOOL 18 - Windows Update reset started"
echo Resetting Windows Update...
net stop wuauserv >nul 2>&1
net stop bits >nul 2>&1
net stop cryptsvc >nul 2>&1
if exist "%SystemRoot%\SoftwareDistribution.old" (rmdir /s /q "%SystemRoot%\SoftwareDistribution.old" >nul 2>&1)
if exist "%SystemRoot%\System32\catroot2.old" (rmdir /s /q "%SystemRoot%\System32\catroot2.old" >nul 2>&1)
ren "%SystemRoot%\SoftwareDistribution" SoftwareDistribution.old
ren "%SystemRoot%\System32\catroot2" catroot2.old
if exist "%SystemRoot%\SoftwareDistribution\" echo WARNING: SoftwareDistribution could not be renamed - a service is still using it.
if exist "%SystemRoot%\System32\catroot2\" echo WARNING: catroot2 could not be renamed - a service is still using it.
net start wuauserv >nul 2>&1
net start bits >nul 2>&1
net start cryptsvc >nul 2>&1
echo Windows Update reset complete.
call :Log "TOOL 18 - Windows Update reset completed"
pause >nul
goto :main
:19
%std%

:: Check current state of SysMain to determine toggle direction
for /f "tokens=4" %%S in ('sc query "SysMain" ^| findstr "STATE"') do set "sysmain_state=%%S"
if /i "%sysmain_state%"=="STOPPED" (
    echo ========================================================
    echo               Re-enable Services
    echo ========================================================
    echo.
    echo  The following services are currently DISABLED:
    echo.
    echo    - DiagTrack        ^(Windows telemetry^)
    echo    - dmwappushservice ^(Device push notifications^)
    echo    - SysMain          ^(Superfetch - memory preloading^)
    echo.
    echo  NOTE: Re-enabling SysMain is recommended for HDDs.
    echo  On SSD systems it provides no benefit.
    echo.
    echo  Proceed? ^(y/n^)
    echo ========================================================
    set "confirm=" & set /p confirm="> "
    if /i not "!confirm!"=="y" (
        echo Cancelled. Returning to menu...
        timeout /t 2 /nobreak >nul
        goto :main
    )
    echo.
    echo Re-enabling services...
    sc config "DiagTrack" start=auto >nul 2>&1
    sc config "dmwappushservice" start=demand >nul 2>&1
    sc config "SysMain" start=auto >nul 2>&1
    sc start "DiagTrack" >nul 2>&1
    sc start "dmwappushservice" >nul 2>&1
    sc start "SysMain" >nul 2>&1
    echo Done. Services re-enabled.
    call :Log "TOOL 19 - Services re-enabled"
) else (
    echo ========================================================
    echo               Disable Unnecessary Services
    echo ========================================================
    echo.
    echo  This will disable the following services:
    echo.
    echo    - DiagTrack        ^(Windows telemetry^)
    echo    - dmwappushservice ^(Device push notifications^)
    echo    - SysMain          ^(Superfetch - memory preloading^)
    echo.
    echo  NOTE: Disabling SysMain is recommended for SSDs only.
    echo  On HDD systems it may REDUCE performance.
    echo.
    echo  Proceed? ^(y/n^)
    echo ========================================================
    set "confirm=" & set /p confirm="> "
    if /i not "!confirm!"=="y" (
        echo Cancelled. Returning to menu...
        timeout /t 2 /nobreak >nul
        goto :main
    )
    echo.
    echo Disabling services...
    sc config "DiagTrack" start=disabled >nul 2>&1
    sc config "dmwappushservice" start=disabled >nul 2>&1
    sc config "SysMain" start=disabled >nul 2>&1
    sc stop "DiagTrack" >nul 2>&1
    sc stop "dmwappushservice" >nul 2>&1
    sc stop "SysMain" >nul 2>&1
    echo Done. Services disabled.
    call :Log "TOOL 19 - Services disabled"
    echo.
    echo To manually re-enable run this tool again.
)
echo.
pause >nul
goto :main
:20
%std%
echo ============================================================
echo            Clear a Stuck "Restart Pending" Flag
echo ============================================================
echo.
reg query "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager" /v PendingFileRenameOperations >nul 2>&1
if errorlevel 1 (
    echo  Nothing to clear - no file changes are waiting for a restart.
    pause >nul
    goto :main
)
echo  Windows has file changes queued for the next restart,
echo  usually from an update or an installer.
echo.
echo  Restart first - that applies them. Only clear the queue if an
echo  installer still says a restart is required after restarting.
echo.
echo  Type CONFIRM to clear it, or anything else to cancel:
echo ============================================================
set "confirm=" & set /p confirm="> "
if not "%confirm%"=="CONFIRM" goto :main
call :Log "TOOL 20 - Pending restart queue cleared"
reg query "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager" /v PendingFileRenameOperations > "%DESKTOP%\PendingRestart_backup.txt" 2>nul
reg delete "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager" /v PendingFileRenameOperations /f >nul 2>&1
echo Done. A record of what was queued is on your Desktop.
pause >nul
goto :main
:21
%std%
echo ============================================================
echo                  RAM Optimizer
echo ============================================================
echo.
echo  This tool will:
echo    - Trim working set of high memory processes
echo    - Flush DNS cache
echo    - Normalize Explorer process priority
echo.
echo  Continue? (y/n)
echo ============================================================
set "confirm=" & set /p confirm="> "
if /i not "%confirm%"=="y" goto :main
call :Log "TOOL 21 - RAM optimizer started"
echo Optimizing RAM usage...
echo.

:: Force Windows to reclaim memory from idle processes
powershell.exe -Command "Get-Process | Where-Object {$_.WorkingSet -gt 10MB} | ForEach-Object { $_.MinWorkingSet = 1MB }" 2>nul

:: Clear DNS cache (frees some memory and network buffers)
ipconfig /flushdns >nul

:: Trim system working set via process priority normalization
powershell.exe -Command "Get-Process explorer | ForEach-Object { $_.PriorityClass = 'Normal' }" >nul 2>&1

echo Done. Some memory has been returned to the available pool.
echo Note: For deeper RAM cleanup, consider restarting background apps.
call :Log "TOOL 21 - RAM optimizer completed"
pause>nul
goto :main
:22
%std%
call :Log "TOOL 22 - Broken Shortcut Cleaner started"
echo ============================================================
echo            Broken Shortcut Cleaner
echo ============================================================
echo.
echo Scanning for broken shortcuts...
echo.
call :do_shortcut_clean
call :Log "TOOL 22 - Broken Shortcut Cleaner completed - removed !count! broken shortcut(s)"
echo Done. Press any key to return to menu.
pause >nul
goto :main
:::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:Log
set "timestamp=%date% %time:~0,8%"
echo [%timestamp%] %~1>> "%DESKTOP%\SystemCheckup_Log.txt"
goto :eof
:::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:get_drive
cls & color 0F
echo ========================================================
echo                    Select Drive
echo ========================================================
echo.
echo  Enter a drive letter (e.g. C) or type 2 for dual drive.
echo.
set /p drive="> "
if /i "%drive%"=="2" (
    set /p drive1="Windows main drive letter: "
    set /p drive2="Secondary drive letter: "
    if not exist "!drive1!:\" (
        echo.
        echo Drive !drive1!: not found. Please try again.
        timeout /t 2 /nobreak >nul
        goto :get_drive
    )
    if not exist "!drive2!:\" (
        echo.
        echo Drive !drive2!: not found. Please try again.
        timeout /t 2 /nobreak >nul
        goto :get_drive
    )
) else (
    if not exist "%drive%:\" (
        echo.
        echo Drive %drive%: not found. Please try again.
        timeout /t 2 /nobreak >nul
        goto :get_drive
    )
)
goto :eof
:::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:admin_menu
cls & mode con: cols=60 lines=20 & color 0F
echo ============================================================
echo                    Admin Menu
echo ============================================================
echo.
echo   1. Create a Restore Point
echo   2. Delete all Restore Points
echo   3. View log file
echo   4. Clear log file
echo   5. Change password
echo.
echo   Type 'back' to return to main menu
echo ============================================================
echo.
set "admin_choice=" & set /p admin_choice="> "
if "%admin_choice%"=="back" goto :main
if "%admin_choice%"=="1" goto :admin_restore_create
if "%admin_choice%"=="2" goto :admin_restore_del
if "%admin_choice%"=="3" goto :admin_view_log
if "%admin_choice%"=="4" goto :admin_clear_log
if "%admin_choice%"=="5" goto :register
goto :admin_menu

:admin_restore_create
cls
call :do_restore_point
if errorlevel 1 (
    echo Restore point creation failed. Aborting...
    pause
    goto :admin_menu
)
call :Log "ADMIN - Restore point created by %username%"
timeout /t 2 /nobreak >nul
goto :admin_menu

:admin_restore_del
cls
echo ============================================================
echo                       WARNING
echo ============================================================
echo.
echo  This will permanently delete ALL restore points.
echo  This cannot be undone.
echo.
echo  Type CONFIRM to proceed or anything else to cancel:
echo ============================================================
set "confirm=" & set /p confirm="> "
if not "%confirm%"=="CONFIRM" (
    echo Cancelled.
    timeout /t 2 /nobreak >nul
    goto :admin_menu
)
vssadmin delete shadows /all /Quiet
call :Log "ADMIN - All restore points deleted by %username%"
echo Done.
timeout /t 2 /nobreak >nul
goto :admin_menu

:admin_view_log
cls & mode con: cols=120 lines=30
if exist "%DESKTOP%\SystemCheckup_Log.txt" (
    type "%DESKTOP%\SystemCheckup_Log.txt"
) else (
    echo No log file found.
)
echo.
pause>nul
goto :admin_menu

:admin_clear_log
cls
echo Clear the log file? (y/n)
set "confirm=" & set /p confirm="> "
if /i not "%confirm%"=="y" goto :admin_menu
del /f /q "%DESKTOP%\SystemCheckup_Log.txt" >nul 2>&1
call :Log "ADMIN - Log file cleared by %username%"
echo Log cleared.
timeout /t 2 /nobreak >nul
goto :admin_menu
:::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:do_cleanup
for /f %%S in ('powershell -NoProfile -Command "[int]((Get-PSDrive $env:SystemDrive.Substring(0,1)).Free/1MB)"') do set "free_before=%%S"
echo.
set "edit=" & set /p edit="Edit sageset before cleanup? (y/n): "
if /i "%edit%"=="y" (
    cleanmgr /sageset:99
    echo Sageset saved. Press any key to start cleanup...
    pause >nul
)
echo.
echo Starting cleanup...
taskkill /f /im explorer.exe >nul 2>&1
timeout /t 2 /nobreak >nul
echo.

:: ---------- Temp files ----------
Call :Color C "[01/50] " & Call :Color B "Clearing user temp folders..."
echo.
if exist "%TEMP%" (
    del /f /s /q "%TEMP%\*" >nul 2>&1
    rmdir /s /q "%TEMP%" >nul 2>&1
    md "%TEMP%" >nul 2>&1
)
if exist "%TMP%" del /f /s /q "%TMP%\*" >nul 2>&1
if exist "%LOCALAPPDATA%\Temp" del /f /s /q "%LOCALAPPDATA%\Temp\*" >nul 2>&1

Call :Color C "[02/50] " & Call :Color B "Clearing low-integrity temp files..."
echo.
if exist "%USERPROFILE%\AppData\LocalLow\Temp" del /f /s /q "%USERPROFILE%\AppData\LocalLow\Temp\*" >nul 2>&1

Call :Color C "[03/50] " & Call :Color B "Clearing Windows temp..."
echo.
if exist "%SystemRoot%\Temp" del /f /s /q "%SystemRoot%\Temp\*" >nul 2>&1

Call :Color C "[04/50] " & Call :Color B "Clearing system account temp folders..."
echo.
for %%T in ("%SystemRoot%\ServiceProfiles\LocalService\AppData\Local\Temp" "%SystemRoot%\ServiceProfiles\NetworkService\AppData\Local\Temp" "%SystemRoot%\System32\config\systemprofile\AppData\Local\Temp") do (
    if exist "%%~T" del /f /s /q "%%~T\*" >nul 2>&1
)

Call :Color C "[05/50] " & Call :Color B "Clearing Store app temp files..."
echo.
for /d %%P in ("%LOCALAPPDATA%\Packages\*") do (
    if exist "%%P\TempState" del /f /s /q "%%P\TempState\*" >nul 2>&1
    if exist "%%P\AC\Temp" del /f /s /q "%%P\AC\Temp\*" >nul 2>&1
)

Call :Color C "[06/50] " & Call :Color B "Clearing recent files list (jump list pins kept)..."
echo.
if exist "%APPDATA%\Microsoft\Windows\Recent" del /f /q "%APPDATA%\Microsoft\Windows\Recent\*.lnk" >nul 2>&1

Call :Color C "[07/50] " & Call :Color B "Clearing thumbnail cache..."
echo.
if exist "%LOCALAPPDATA%\Microsoft\Windows\Explorer" del /f /q "%LOCALAPPDATA%\Microsoft\Windows\Explorer\thumbcache_*.db" >nul 2>&1

Call :Color C "[08/50] " & Call :Color B "Clearing icon cache..."
echo.
if exist "%LOCALAPPDATA%\IconCache.db" del /f /q "%LOCALAPPDATA%\IconCache.db" >nul 2>&1
if exist "%LOCALAPPDATA%\Microsoft\Windows\Explorer" del /f /q "%LOCALAPPDATA%\Microsoft\Windows\Explorer\iconcache_*.db" >nul 2>&1

Call :Color C "[09/50] " & Call :Color B "Clearing font cache..."
echo.
net stop FontCache >nul 2>&1
net stop FontCache3.0.0.0 >nul 2>&1
if exist "%SystemRoot%\ServiceProfiles\LocalService\AppData\Local\FontCache" del /f /s /q "%SystemRoot%\ServiceProfiles\LocalService\AppData\Local\FontCache\*" >nul 2>&1
net start FontCache >nul 2>&1

Call :Color C "[10/50] " & Call :Color B "Clearing Windows internet cache..."
echo.
if exist "%LOCALAPPDATA%\Microsoft\Windows\INetCache" del /f /s /q "%LOCALAPPDATA%\Microsoft\Windows\INetCache\*" >nul 2>&1
if exist "%LOCALAPPDATA%\Microsoft\Windows\WebCache" del /f /s /q "%LOCALAPPDATA%\Microsoft\Windows\WebCache\*" >nul 2>&1

Call :Color C "[11/50] " & Call :Color B "Clearing notification image cache..."
echo.
if exist "%LOCALAPPDATA%\Microsoft\Windows\ActionCenterCache" del /f /s /q "%LOCALAPPDATA%\Microsoft\Windows\ActionCenterCache\*" >nul 2>&1

Call :Color C "[12/50] " & Call :Color B "Clearing Remote Desktop cache..."
echo.
if exist "%LOCALAPPDATA%\Microsoft\Terminal Server Client\Cache" del /f /s /q "%LOCALAPPDATA%\Microsoft\Terminal Server Client\Cache\*" >nul 2>&1

:: ---------- Logs and crash dumps ----------
Call :Color C "[13/50] " & Call :Color B "Clearing error reports..."
echo.
if exist "%LOCALAPPDATA%\Microsoft\Windows\WER" del /f /s /q "%LOCALAPPDATA%\Microsoft\Windows\WER\*" >nul 2>&1
if exist "%ProgramData%\Microsoft\Windows\WER" del /f /s /q "%ProgramData%\Microsoft\Windows\WER\*" >nul 2>&1

Call :Color C "[14/50] " & Call :Color B "Clearing app crash dumps older than 30 days..."
echo.
forfiles /p "%LOCALAPPDATA%\CrashDumps" /m *.dmp /d -30 /c "cmd /c del /f /q @path" >nul 2>&1

Call :Color C "[15/50] " & Call :Color B "Clearing system crash dumps older than 30 days..."
echo.
forfiles /p "%SystemRoot%\Minidump" /m *.dmp /d -30 /c "cmd /c del /f /q @path" >nul 2>&1
forfiles /p "%SystemRoot%" /m MEMORY.DMP /d -30 /c "cmd /c del /f /q @path" >nul 2>&1

Call :Color C "[16/50] " & Call :Color B "Clearing kernel reports older than 30 days..."
echo.
forfiles /p "%SystemRoot%\LiveKernelReports" /s /m *.dmp /d -30 /c "cmd /c del /f /q @path" >nul 2>&1

Call :Color C "[17/50] " & Call :Color B "Clearing CBS logs..."
echo.
if exist "%SystemRoot%\Logs\CBS" del /f /s /q "%SystemRoot%\Logs\CBS\*" >nul 2>&1

Call :Color C "[18/50] " & Call :Color B "Clearing DISM logs..."
echo.
if exist "%SystemRoot%\Logs\DISM" del /f /s /q "%SystemRoot%\Logs\DISM\*" >nul 2>&1

Call :Color C "[19/50] " & Call :Color B "Clearing device install logs..."
echo.
del /f /q "%SystemRoot%\INF\setupapi.*.log" >nul 2>&1

Call :Color C "[20/50] " & Call :Color B "Clearing Windows debug logs..."
echo.
if exist "%SystemRoot%\debug" del /f /q "%SystemRoot%\debug\*.log" >nul 2>&1

Call :Color C "[21/50] " & Call :Color B "Clearing Windows servicing logs..."
echo.
for %%L in (waasmedic SIH NetSetup) do (
    if exist "%SystemRoot%\Logs\%%L" del /f /s /q "%SystemRoot%\Logs\%%L\*" >nul 2>&1
)

Call :Color C "[22/50] " & Call :Color B "Clearing Windows Defender scan history..."
echo.
if exist "%ProgramData%\Microsoft\Windows Defender\Scans\History" del /f /s /q "%ProgramData%\Microsoft\Windows Defender\Scans\History\*" >nul 2>&1

:: ---------- Windows Update ----------
Call :Color C "[23/50] " & Call :Color B "Clearing Delivery Optimization cache..."
echo.
if exist "%SystemRoot%\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache" del /f /s /q "%SystemRoot%\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache\*" >nul 2>&1

Call :Color C "[24/50] " & Call :Color B "Clearing Windows Update download cache..."
echo.
net stop wuauserv >nul 2>&1
if exist "%SystemRoot%\SoftwareDistribution\Download" del /f /s /q "%SystemRoot%\SoftwareDistribution\Download\*" >nul 2>&1
if exist "%SystemRoot%\Logs\WindowsUpdate" del /f /s /q "%SystemRoot%\Logs\WindowsUpdate\*" >nul 2>&1
net start wuauserv >nul 2>&1

Call :Color C "[25/50] " & Call :Color B "Clearing Windows Installer patch cache..."
echo.
if exist "%SystemRoot%\Installer\$PatchCache$" rmdir /s /q "%SystemRoot%\Installer\$PatchCache$" >nul 2>&1

:: ---------- Graphics shader caches - rebuilt on next game launch ----------
Call :Color C "[26/50] " & Call :Color B "Clearing DirectX shader cache..."
echo.
if exist "%LOCALAPPDATA%\D3DSCache" del /f /s /q "%LOCALAPPDATA%\D3DSCache\*" >nul 2>&1

Call :Color C "[27/50] " & Call :Color B "Clearing NVIDIA shader cache..."
echo.
for %%C in ("%LOCALAPPDATA%\NVIDIA\DXCache" "%LOCALAPPDATA%\NVIDIA\GLCache" "%USERPROFILE%\AppData\LocalLow\NVIDIA\DXCache" "%USERPROFILE%\AppData\LocalLow\NVIDIA\PerDriverVersion\DXCache" "%USERPROFILE%\AppData\LocalLow\NVIDIA\PerDriverCache\DXCache" "%APPDATA%\NVIDIA\ComputeCache") do (
    if exist "%%~C" del /f /s /q "%%~C\*" >nul 2>&1
)

Call :Color C "[28/50] " & Call :Color B "Clearing AMD shader cache..."
echo.
for %%C in (DxCache DxcCache GLCache VkCache) do (
    if exist "%LOCALAPPDATA%\AMD\%%C" del /f /s /q "%LOCALAPPDATA%\AMD\%%C\*" >nul 2>&1
)

Call :Color C "[29/50] " & Call :Color B "Clearing Intel shader cache..."
echo.
if exist "%USERPROFILE%\AppData\LocalLow\Intel\ShaderCache" del /f /s /q "%USERPROFILE%\AppData\LocalLow\Intel\ShaderCache\*" >nul 2>&1

:: ---------- Browsers - cache only, history, cookies and passwords are kept ----------
Call :Color C "[30/50] " & Call :Color B "Clearing Chrome cache (all profiles)..."
echo.
call :clean_chromium "%LOCALAPPDATA%\Google\Chrome\User Data"

Call :Color C "[31/50] " & Call :Color B "Clearing Edge cache (all profiles)..."
echo.
call :clean_chromium "%LOCALAPPDATA%\Microsoft\Edge\User Data"

Call :Color C "[32/50] " & Call :Color B "Clearing Firefox cache..."
echo.
for /d %%P in ("%LOCALAPPDATA%\Mozilla\Firefox\Profiles\*") do (
    if exist "%%P\cache2" rd /s /q "%%P\cache2" >nul 2>&1
    if exist "%%P\startupCache" rd /s /q "%%P\startupCache" >nul 2>&1
)

Call :Color C "[33/50] " & Call :Color B "Clearing Brave cache..."
echo.
call :clean_chromium "%LOCALAPPDATA%\BraveSoftware\Brave-Browser\User Data"

Call :Color C "[34/50] " & Call :Color B "Clearing Opera and Opera GX cache..."
echo.
call :clean_chromium "%LOCALAPPDATA%\Opera Software"
call :clean_chromium "%APPDATA%\Opera Software"

Call :Color C "[35/50] " & Call :Color B "Clearing Vivaldi cache..."
echo.
call :clean_chromium "%LOCALAPPDATA%\Vivaldi\User Data"

:: ---------- Apps ----------
Call :Color C "[36/50] " & Call :Color B "Clearing Teams cache..."
echo.
for %%C in ("Cache" "Code Cache" "GPUCache" "blob_storage" "tmp") do (
    if exist "%APPDATA%\Microsoft\Teams\%%~C" del /f /s /q "%APPDATA%\Microsoft\Teams\%%~C\*" >nul 2>&1
)
if exist "%LOCALAPPDATA%\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams" del /f /s /q "%LOCALAPPDATA%\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams\*" >nul 2>&1

Call :Color C "[37/50] " & Call :Color B "Clearing Discord cache..."
echo.
for %%C in ("Cache" "Code Cache" "GPUCache") do (
    if exist "%APPDATA%\discord\%%~C" del /f /s /q "%APPDATA%\discord\%%~C\*" >nul 2>&1
)

Call :Color C "[38/50] " & Call :Color B "Clearing Slack cache..."
echo.
for %%C in ("Cache" "Code Cache" "GPUCache") do (
    if exist "%APPDATA%\Slack\%%~C" del /f /s /q "%APPDATA%\Slack\%%~C\*" >nul 2>&1
)

Call :Color C "[39/50] " & Call :Color B "Clearing Zoom logs..."
echo.
if exist "%APPDATA%\Zoom\logs" del /f /s /q "%APPDATA%\Zoom\logs\*" >nul 2>&1

Call :Color C "[40/50] " & Call :Color B "Clearing Spotify cache..."
echo.
if exist "%LOCALAPPDATA%\Spotify\Storage" del /f /s /q "%LOCALAPPDATA%\Spotify\Storage\*" >nul 2>&1
if exist "%LOCALAPPDATA%\Spotify\Data" del /f /s /q "%LOCALAPPDATA%\Spotify\Data\*" >nul 2>&1

Call :Color C "[41/50] " & Call :Color B "Clearing Steam web cache, logs and dumps..."
echo.
for %%C in ("%LOCALAPPDATA%\Steam\htmlcache" "%ProgramFiles(x86)%\Steam\appcache\httpcache" "%ProgramFiles(x86)%\Steam\logs" "%ProgramFiles(x86)%\Steam\dumps") do (
    if exist "%%~C" del /f /s /q "%%~C\*" >nul 2>&1
)

Call :Color C "[42/50] " & Call :Color B "Clearing Epic Games Launcher web cache and logs..."
echo.
for /d %%W in ("%LOCALAPPDATA%\EpicGamesLauncher\Saved\webcache*") do rd /s /q "%%W" >nul 2>&1
if exist "%LOCALAPPDATA%\EpicGamesLauncher\Saved\Logs" del /f /s /q "%LOCALAPPDATA%\EpicGamesLauncher\Saved\Logs\*" >nul 2>&1

Call :Color C "[43/50] " & Call :Color B "Clearing VS Code cache..."
echo.
for %%C in ("Cache" "CachedData" "Code Cache" "GPUCache" "logs") do (
    if exist "%APPDATA%\Code\%%~C" del /f /s /q "%APPDATA%\Code\%%~C\*" >nul 2>&1
)

Call :Color C "[44/50] " & Call :Color B "Clearing Office add-in cache..."
echo.
if exist "%LOCALAPPDATA%\Microsoft\Office\16.0\Wef" del /f /s /q "%LOCALAPPDATA%\Microsoft\Office\16.0\Wef\*" >nul 2>&1

Call :Color C "[45/50] " & Call :Color B "Clearing OneDrive logs..."
echo.
if exist "%LOCALAPPDATA%\Microsoft\OneDrive\logs" del /f /s /q "%LOCALAPPDATA%\Microsoft\OneDrive\logs\*" >nul 2>&1

Call :Color C "[46/50] " & Call :Color B "Clearing Java download cache..."
echo.
if exist "%USERPROFILE%\AppData\LocalLow\Sun\Java\Deployment\cache" del /f /s /q "%USERPROFILE%\AppData\LocalLow\Sun\Java\Deployment\cache\*" >nul 2>&1

Call :Color C "[47/50] " & Call :Color B "Clearing NVIDIA app web cache..."
echo.
for %%C in ("%LOCALAPPDATA%\NVIDIA Corporation\NVIDIA app\CefCache" "%LOCALAPPDATA%\NVIDIA Corporation\NVIDIA GeForce Experience\CefCache") do (
    if exist "%%~C" del /f /s /q "%%~C\*" >nul 2>&1
)

:: ---------- Leftover driver installers ----------
Call :Color C "[48/50] " & Call :Color B "Removing NVIDIA driver installer leftovers..."
echo.
if exist "%SystemDrive%\NVIDIA" rd /s /q "%SystemDrive%\NVIDIA" >nul 2>&1
if exist "%ProgramData%\NVIDIA Corporation\Downloader" del /f /s /q "%ProgramData%\NVIDIA Corporation\Downloader\*" >nul 2>&1

Call :Color C "[49/50] " & Call :Color B "Removing AMD driver installer leftovers..."
echo.
if exist "%SystemDrive%\AMD" rd /s /q "%SystemDrive%\AMD" >nul 2>&1

:: ---------- Recycle Bin ----------
Call :Color C "[50/50] " & Call :Color B "Emptying Recycle Bin on all drives..."
echo.
powershell -NoProfile -Command "Clear-RecycleBin -Force -ErrorAction SilentlyContinue" >nul 2>&1

echo.
cleanmgr /sagerun:99
for /f %%S in ('powershell -NoProfile -Command "[int]((Get-PSDrive $env:SystemDrive.Substring(0,1)).Free/1MB)"') do set "free_after=%%S"
set /a freed=free_after-free_before
echo Freed %freed% MB on %SystemDrive%
goto :eof
:::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:clean_chromium
:: Argument: a Chromium browser's User Data folder. Clears caches in every
:: profile; history, cookies, passwords and extensions are not touched.
if not exist "%~1" goto :eof
for /d %%P in ("%~1\*") do (
    for %%C in ("Cache" "Code Cache" "GPUCache") do (
        if exist "%%P\%%~C" del /f /s /q "%%P\%%~C\*" >nul 2>&1
    )
)
for %%C in ("ShaderCache" "GrShaderCache" "GraphiteDawnCache" "Crashpad\reports") do (
    if exist "%~1\%%~C" del /f /s /q "%~1\%%~C\*" >nul 2>&1
)
goto :eof
:::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:do_restore_point
echo Creating a new Restore Point...
for /f "tokens=* USEBACKQ" %%F IN (`time /t`) DO set "rp_time=%%F"
set "rp_time=!rp_time::=_!"
reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore" /v SystemRestorePointCreationFrequency /t REG_DWORD /d 0 /f >nul 2>&1
powershell.exe -NoProfile -Command ^
  "try { Checkpoint-Computer -Description 'System_Checkup_%rp_time%' -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop; exit 0 } catch { Write-Host $_.Exception.Message; exit 1 }"
set "rp_result=%errorlevel%"
reg delete "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore" /v SystemRestorePointCreationFrequency /f >nul 2>&1
if not "%rp_result%"=="0" (
    echo Failed to create Restore Point.
    exit /b 1
)
echo Restore Point Created.
exit /b 0
:::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:do_chkdsk
if "%drive%"=="2" (
    echo y|chkdsk "%drive1%:" /F /R /perf /scan
    echo y|chkdsk "%drive2%:" /F /R /perf /scan
) else echo y|chkdsk "%drive%:" /F /R /perf /scan
goto :eof
:::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:do_full_repair
ipconfig /flushdns
dism /online /cleanup-image /restorehealth
sfc /scannow
dism /online /cleanup-image /startcomponentcleanup
call :do_chkdsk
echo.
start explorer.exe
echo Process finished, press any key to restart your system.
pause>nul & shutdown -r -t 1
exit
:::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:do_shortcut_clean
set "SC_OUT=%TEMP%\broken_shortcuts.txt"
set "count=0"
if exist "%SC_OUT%" del /f /q "%SC_OUT%"
powershell -NoProfile -Command ^
    "$shell = New-Object -COM WScript.Shell;" ^
    "$locations = @(" ^
    "  $env:DESKTOP," ^
    "  (Join-Path $env:PUBLIC 'Desktop')," ^
    "  (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs')," ^
    "  (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs')," ^
    "  (Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch')" ^
    ");" ^
    "foreach ($loc in $locations) {" ^
    "  if (Test-Path -LiteralPath $loc) {" ^
    "    Get-ChildItem -LiteralPath $loc -Filter '*.lnk' -Recurse -ErrorAction SilentlyContinue | ForEach-Object {" ^
    "      try {" ^
    "        $target = $shell.CreateShortcut($_.FullName).TargetPath;" ^
    "        $root = '';" ^
    "        if ($target) { $root = [IO.Path]::GetPathRoot($target) };" ^
    "        if ($root -and -not $root.StartsWith('\\') -and (Test-Path -LiteralPath $root) -and -not (Test-Path -LiteralPath $target)) {" ^
    "          Add-Content -LiteralPath $env:SC_OUT -Value $_.FullName -Encoding UTF8;" ^
    "          Write-Host ('  [BROKEN] ' + $_.FullName)" ^
    "        }" ^
    "      } catch {}" ^
    "    }" ^
    "  }" ^
    "}"
if not exist "%SC_OUT%" (
    echo No broken shortcuts found.
    goto :eof
)
for /f %%C in ('powershell -NoProfile -Command "@(Get-Content -LiteralPath $env:SC_OUT).Count"') do set "count=%%C"
echo.
echo Found %count% broken shortcut(s).
echo.
set "confirm=" & set /p confirm="Delete all broken shortcuts? (y/n): "
if /i not "%confirm%"=="y" (
    set "count=0"
    del /f /q "%SC_OUT%"
    goto :eof
)
powershell -NoProfile -Command ^
    "Get-Content -LiteralPath $env:SC_OUT | ForEach-Object {" ^
    "  Remove-Item -LiteralPath $_ -Force -ErrorAction SilentlyContinue;" ^
    "  if (Test-Path -LiteralPath $_) { Write-Host ('  [FAILED]  ' + $_) } else { Write-Host ('  [DELETED] ' + $_) }" ^
    "}"
del /f /q "%SC_OUT%"
echo.
goto :eof
:::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:do_cpu_fix
reg add "HKCU\Software\Microsoft\input" /v IsInputAppPreloadEnabled /t REG_DWORD /d 0 /f >nul
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Dsh" /v IsPrelaunchEnabled /t REG_DWORD /d 0 /f >nul
echo Explorer CPU registry fix applied.
goto :eof
:::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::
:Color
SetLocal EnableExtensions EnableDelayedExpansion
Set "Text=%~2"
If Not Defined Text (Set Text=^")
Subst `: "!Temp!" >Nul &`: &Cd \
If Not Exist `.7 (
Echo(|(Pause >Nul &Findstr "^" >`)
Set /P "=." >>` <Nul
For /F "delims=;" %%# In (
'"Prompt $H;&For %%_ In (_) Do Rem"') Do (
Set /P "=%%#%%#%%#" <Nul >`.3
Set /P "=%%#%%#%%#%%#%%#" <Nul >`.5
Set /P "=%%#%%#%%#%%#%%#%%#%%#" <Nul >`.7))
Set /P "LF=" <` &Set "LF=!LF:~0,1!"
For %%# in ("!LF!") Do For %%_ In (
\ / :) Do Set "Text=!Text:%%_=%%~#%%_%%~#!"
For /F delims^=^ eol^= %%# in ("!Text!") Do (
If #==#! SetLocal DisableDelayedExpansion
If \==%%# (Findstr /A:%~1 . \` Nul
Type `.3) Else If /==%%# (Findstr /A:%~1 . /.\` Nul
Type `.5) Else (Echo %%#\..\`>`.dat
Findstr /F:`.dat /A:%~1 .
Type `.7))
If "\n"=="%~3" (Echo()
Goto :Eof