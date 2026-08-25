@echo off
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *  Copyright (c) 2020-2023 Robert Bosch Manufacturing Solutions GmbH        */
rem *  All rights reserved.                                                     */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem * Startup file for target system running in HMI mode connected to TwinCAT   */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem * V1.40  26.07.2023 - car2fe                                                */
rem *   added this header                                                       */
rem * V1.30  16.07.2021 - car2fe                                                */
rem *   removed unnecessary jump to end                                         */
rem * V1.20  02.03.2021 - car2fe                                                */
rem *   added hot-pluggable mPad                                                */
rem * V1.10  20.07.2020 - car2fe                                                */
rem *   added NxWaitForLanConnected.vbs for waiting for network                 */
rem * V1.00  08.07.2020 - car2fe                                                */
rem *   initial version                                                         */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
pushd %~dp0

rem application runs on Opcon user account only
if not %USERNAME%==%OPCON_USER_ACCOUNT% goto End

echo ***************************************
echo * Waiting for network connected       *
echo ***************************************
cscript //nologo %OPCON_SYS_PATH%\NxWaitForLanConnected.vbs "C-LAN" 3600
if %errorlevel% geq 1 (
  pause
  goto End
)

rem start hot-pluggable mPad if configured
if not "%OPCON_CONTROL_TYPE%"=="mPad"              goto NoHPmPad
if not exist %OPCON_SYS_PATH%\mPadHotplugStart.Bat goto NoHPmPad
if not exist %OPCON_APP_PATH%\mPadHotplug.Dat      goto NoHPmPad
call %OPCON_SYS_PATH%\mPadHotplugStart.Bat
if %errorlevel% geq 1 goto End
:NoHPmPad

echo ***************************************
echo * Synchronize time and state with PLC *
echo ***************************************
%OPCON_SYS_PATH%\OpconTcSystemHelper /TimeSync /TsCfgFile:"%OPCON_APP_PATH%\HMI\OpCon.HMI.Modulo.vwn" /WaitStarted /Timeout:3600
if %errorlevel% geq 1 (
  pause
  goto End
)

rem start QCD
if not exist %OPCON_APP_PATH%\StartQcd.Bat goto SkipQcd
call %OPCON_APP_PATH%\StartQcd.Bat
if %errorlevel% geq 1 goto End
:SkipQcd

rem start HMI
if not exist %OPCON_APP_PATH%\StartHmi.Bat goto SkipHmi
call %OPCON_APP_PATH%\StartHmi.Bat
if %errorlevel% geq 1 goto End
:SkipHmi


:End
popd
