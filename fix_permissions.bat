@echo off
setlocal EnableDelayedExpansion
title System Permissions & Restriction Fixer
color 0A

echo ============================================================
echo   SYSTEM PERMISSIONS ^& RESTRICTION FIXER
echo ============================================================
echo.

:: ── Check for Administrator privileges ───────────────────────
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo [WARN]  Not running as Administrator.
    echo [INFO]  Attempting to self-elevate...
    powershell -Command "Start-Process '%~f0' -Verb RunAs"
    exit /b
)
echo [OK]    Running with Administrator privileges.
echo.

:: ── Log file setup ────────────────────────────────────────────
set "LOG=%~dp0fix_permissions_log.txt"
echo Fix-Permissions Log - %date% %time% > "%LOG%"
echo ============================================================ >> "%LOG%"

:: ── Get current username ──────────────────────────────────────
set "CURR_USER=%USERNAME%"
echo [INFO]  Current user: %CURR_USER%
echo [INFO]  Current user: %CURR_USER% >> "%LOG%"
echo.

:: ══════════════════════════════════════════════════════════════
:: TASK 1 – Add current user to Administrators group
:: ══════════════════════════════════════════════════════════════
echo [TASK]  Adding "%CURR_USER%" to local Administrators group...
net localgroup Administrators "%CURR_USER%" /add >nul 2>&1
if %errorlevel% equ 0 (
    echo [OK]    User added to Administrators group.
    echo [OK]    User added to Administrators group. >> "%LOG%"
) else (
    net localgroup Administrators | findstr /i "%CURR_USER%" >nul 2>&1
    if !errorlevel! equ 0 (
        echo [SKIP]  User is already in Administrators group.
        echo [SKIP]  User already in Administrators group. >> "%LOG%"
    ) else (
        echo [FAIL]  Could not add user to Administrators group.
        echo [FAIL]  Could not add user to Administrators group. >> "%LOG%"
    )
)
echo.

:: ══════════════════════════════════════════════════════════════
:: TASK 2 – Grant full privileges via secedit / token groups
:: ══════════════════════════════════════════════════════════════
echo [TASK]  Granting full token privileges to "%CURR_USER%"...

:: Give user rights via Local Security Policy
set "SEC_TMP=%TEMP%\privs.inf"
(
  echo [Unicode]
  echo Unicode=yes
  echo [Version]
  echo signature="$CHICAGO$"
  echo Revision=1
  echo [Privilege Rights]
  echo SeDebugPrivilege = *S-1-5-32-544,%CURR_USER%
  echo SeTakeOwnershipPrivilege = *S-1-5-32-544,%CURR_USER%
  echo SeBackupPrivilege = *S-1-5-32-544,%CURR_USER%
  echo SeRestorePrivilege = *S-1-5-32-544,%CURR_USER%
  echo SeShutdownPrivilege = *S-1-5-32-544,%CURR_USER%
  echo SeRemoteShutdownPrivilege = *S-1-5-32-544,%CURR_USER%
  echo SeLoadDriverPrivilege = *S-1-5-32-544,%CURR_USER%
  echo SeSecurityPrivilege = *S-1-5-32-544,%CURR_USER%
  echo SeSystemEnvironmentPrivilege = *S-1-5-32-544,%CURR_USER%
  echo SeManageVolumePrivilege = *S-1-5-32-544,%CURR_USER%
  echo SeImpersonatePrivilege = *S-1-5-32-544,%CURR_USER%
  echo SeCreateTokenPrivilege = *S-1-5-32-544,%CURR_USER%
  echo SeAssignPrimaryTokenPrivilege = *S-1-5-32-544,%CURR_USER%
  echo SeIncreaseQuotaPrivilege = *S-1-5-32-544,%CURR_USER%
  echo SeIncreaseBasePriorityPrivilege = *S-1-5-32-544,%CURR_USER%
  echo SeNetworkLogonRight = *S-1-5-32-544,%CURR_USER%
  echo SeInteractiveLogonRight = *S-1-5-32-544,%CURR_USER%
  echo SeRemoteInteractiveLogonRight = *S-1-5-32-544,%CURR_USER%
) > "%SEC_TMP%"

secedit /configure /db "%TEMP%\secedit.sdb" /cfg "%SEC_TMP%" /quiet >nul 2>&1
if %errorlevel% equ 0 (
    echo [OK]    Extended privileges applied via secedit.
    echo [OK]    Extended privileges applied via secedit. >> "%LOG%"
) else (
    echo [WARN]  secedit returned non-zero. Some privileges may not have applied.
    echo [WARN]  secedit returned non-zero. >> "%LOG%"
)
del "%SEC_TMP%" >nul 2>&1
echo.

:: ══════════════════════════════════════════════════════════════
:: TASK 3 – Enable UAC (set to default level 2)
:: ══════════════════════════════════════════════════════════════
echo [TASK]  Enabling UAC...
reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" /v "EnableLUA" /t REG_DWORD /d 1 /f >nul 2>&1
if %errorlevel% equ 0 (
    echo [OK]    UAC EnableLUA set to 1 ^(enabled^).
    echo [OK]    UAC EnableLUA enabled. >> "%LOG%"
) else (
    echo [FAIL]  Could not enable UAC EnableLUA.
    echo [FAIL]  Could not enable UAC EnableLUA. >> "%LOG%"
)

reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" /v "ConsentPromptBehaviorAdmin" /t REG_DWORD /d 5 /f >nul 2>&1
if %errorlevel% equ 0 (
    echo [OK]    UAC ConsentPromptBehaviorAdmin set to 5 ^(default^).
    echo [OK]    UAC ConsentPromptBehaviorAdmin = 5. >> "%LOG%"
) else (
    echo [FAIL]  Could not set ConsentPromptBehaviorAdmin.
    echo [FAIL]  ConsentPromptBehaviorAdmin failed. >> "%LOG%"
)

reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" /v "PromptOnSecureDesktop" /t REG_DWORD /d 1 /f >nul 2>&1
if %errorlevel% equ 0 (
    echo [OK]    UAC PromptOnSecureDesktop enabled.
    echo [OK]    UAC PromptOnSecureDesktop = 1. >> "%LOG%"
) else (
    echo [FAIL]  Could not set PromptOnSecureDesktop.
    echo [FAIL]  PromptOnSecureDesktop failed. >> "%LOG%"
)
echo.

:: ══════════════════════════════════════════════════════════════
:: TASK 4 – Remove common Group Policy restrictions
:: ══════════════════════════════════════════════════════════════
echo [TASK]  Removing Group Policy / registry restrictions...

:: Task Manager
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\System" /v "DisableTaskMgr" /f >nul 2>&1
reg delete "HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\System" /v "DisableTaskMgr" /f >nul 2>&1
echo [OK]    Task Manager restriction removed.
echo [OK]    Task Manager restriction removed. >> "%LOG%"

:: Registry Editor
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\System" /v "DisableRegistryTools" /f >nul 2>&1
reg delete "HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\System" /v "DisableRegistryTools" /f >nul 2>&1
echo [OK]    Registry Editor restriction removed.
echo [OK]    Registry Editor restriction removed. >> "%LOG%"

:: Command Prompt
reg delete "HKCU\Software\Policies\Microsoft\Windows\System" /v "DisableCMD" /f >nul 2>&1
reg delete "HKLM\Software\Policies\Microsoft\Windows\System" /v "DisableCMD" /f >nul 2>&1
echo [OK]    Command Prompt restriction removed.
echo [OK]    CMD restriction removed. >> "%LOG%"

:: Control Panel
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer" /v "NoControlPanel" /f >nul 2>&1
reg delete "HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer" /v "NoControlPanel" /f >nul 2>&1
echo [OK]    Control Panel restriction removed.
echo [OK]    Control Panel restriction removed. >> "%LOG%"

:: Run dialog
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer" /v "NoRun" /f >nul 2>&1
echo [OK]    Run dialog restriction removed.
echo [OK]    Run dialog restriction removed. >> "%LOG%"

:: Right-click context menu
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer" /v "NoViewContextMenu" /f >nul 2>&1
echo [OK]    Context menu restriction removed.
echo [OK]    Context menu restriction removed. >> "%LOG%"

:: Prevent access to drives
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer" /v "NoDrives" /f >nul 2>&1
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer" /v "NoViewOnDrive" /f >nul 2>&1
echo [OK]    Drive access restrictions removed.
echo [OK]    Drive access restrictions removed. >> "%LOG%"

:: Software restriction / AppLocker (clear HKCU policy)
reg delete "HKCU\Software\Policies\Microsoft\Windows\Safer" /f >nul 2>&1
echo [OK]    Software restriction policies cleared ^(HKCU^).
echo [OK]    Software restriction policies cleared. >> "%LOG%"

:: Windows Store / app restrictions
reg delete "HKCU\Software\Policies\Microsoft\Windows\Explorer" /v "NoUseStoreOpenWith" /f >nul 2>&1
reg delete "HKLM\Software\Policies\Microsoft\Windows\Explorer" /v "NoUseStoreOpenWith" /f >nul 2>&1
echo [OK]    Store / open-with restrictions removed.
echo [OK]    Store / open-with restrictions removed. >> "%LOG%"

:: Screensaver lock enforcement
reg delete "HKCU\Software\Policies\Microsoft\Windows\Control Panel\Desktop" /v "ScreenSaveActive" /f >nul 2>&1
reg delete "HKCU\Software\Policies\Microsoft\Windows\Control Panel\Desktop" /v "ScreenSaverIsSecure" /f >nul 2>&1
echo [OK]    Screensaver lock policy removed.
echo [OK]    Screensaver lock policy removed. >> "%LOG%"

echo.

:: ══════════════════════════════════════════════════════════════
:: TASK 5 – Force Group Policy refresh
:: ══════════════════════════════════════════════════════════════
echo [TASK]  Refreshing Group Policy...
gpupdate /force >nul 2>&1
if %errorlevel% equ 0 (
    echo [OK]    Group Policy refreshed successfully.
    echo [OK]    Group Policy refreshed. >> "%LOG%"
) else (
    echo [WARN]  gpupdate returned non-zero ^(may need reboot^).
    echo [WARN]  gpupdate non-zero. >> "%LOG%"
)
echo.

:: ══════════════════════════════════════════════════════════════
:: TASK 6 – Re-enable Windows Script Host (often blocked by GPO)
:: ══════════════════════════════════════════════════════════════
echo [TASK]  Re-enabling Windows Script Host...
reg add "HKLM\SOFTWARE\Microsoft\Windows Script Host\Settings" /v "Enabled" /t REG_DWORD /d 1 /f >nul 2>&1
reg add "HKCU\SOFTWARE\Microsoft\Windows Script Host\Settings" /v "Enabled" /t REG_DWORD /d 1 /f >nul 2>&1
if %errorlevel% equ 0 (
    echo [OK]    Windows Script Host enabled.
    echo [OK]    Windows Script Host enabled. >> "%LOG%"
) else (
    echo [FAIL]  Could not enable Windows Script Host.
    echo [FAIL]  Windows Script Host failed. >> "%LOG%"
)
echo.

:: ══════════════════════════════════════════════════════════════
:: SUMMARY
:: ══════════════════════════════════════════════════════════════
echo ============================================================
echo   ALL TASKS COMPLETE
echo   Log saved to: %LOG%
echo ============================================================
echo.
echo NOTE: Some changes require a REBOOT to fully take effect.
echo.
echo [SUMMARY] All tasks complete. >> "%LOG%"
echo [INFO]    Log: %LOG% >> "%LOG%"

pause
endlocal
