@echo off
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *  Copyright (c) 2023 Robert Bosch Manufacturing Solutions GmbH             */
rem *  All rights reserved.                                                     */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem * Startup file for target system running in HMI mode connected to ctrlX     */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem * V1.00  26.07.03.2023 - car2fe                                             */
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

rem start HMI
if not exist %OPCON_APP_PATH%\StartHmi.Bat goto SkipHmi
call %OPCON_APP_PATH%\StartHmi.Bat
if %errorlevel% geq 1 goto End
:SkipHmi


:End
popd
