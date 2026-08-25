@echo off
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *    All rights reserved.                                                   */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   CollectSupportData.Bat                               */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - Collects support data from Nexeed Automation Control plus target     */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    parameters   %1 - timeout in s                                         */
rem *                 %2 - flag called by rat service (don't stop on errors)    */
rem *                                                                           */
rem *    errorlevel :  0   - command finished with success                      */
rem *                  <>0 - command finished with error                        */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Moduleversions                                                         */
rem *    - V1.00  01.12.2023 - car2fe                                           */
rem *      initial version                                                      */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
pushd %~dp0
Title %~n0
setlocal

rem take over command line parameters
set Timeout=%1
set CalledByRat=%2

if not defined Timeout (
  set Timeout=300
) else (
  set /a Timeout-=20
)

echo *********************************************
echo Collecting support data
echo *********************************************
set SCRIPT="%OPCON_APP_PATH%\CollectSupportData\CollectSupportData.ps1" 
if not exist %SCRIPT% (
  echo ****************************************
  echo Error detected !!!
  echo ****************************************
  echo file   : %~nx0
  echo error  : The script %SCRIPT% is missing on the system.
  pause
  exit /b 1
)
%OPCON_SYS_PATH%\RAT\OpCon.RAT.Exec /Host:127.0.0.1 /Timeout:%Timeout% /User:Privileged /Hide /Command:"powershell -NoLogo -ExecutionPolicy ByPass -NoProfile -File "%OPCON_APP_PATH%\CollectSupportData\CollectSupportData.ps1""
rem do not stop if called by RAT server
if not defined CalledByRat (
  if errorlevel 1 goto Fail
)

goto End

:Fail
echo ****************************************
echo Error detected !!!
echo ****************************************
echo file   : %~nx0
echo error  : %errorlevel%
pause
goto End

:End
popd
exit /b %errorlevel%

