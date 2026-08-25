rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   DeployLicenseServerCxa.Bat                           */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *    Date          :   13.11.2024                                           */
rem *    Version       :   V1.0                                                 */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - deploys Nexeed License Server to target system                       */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    parameters   %1 - base directory (station root)                        */
rem *                 %2 - hostname                                             */
rem *                 %3 - username                                             */
rem *                 %4 - password                                             */
rem *                 %5 - port                                                 */
rem *                                                                           */
rem *    errorlevel :  0 - command finished with success                        */
rem *                 10 - caller did not provide argument                      */
rem *           other<>0 - command finished with error                          */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Moduleversions                                                         */
rem *    - V1.0  13.11.2024                                                     */
rem *      initial version                                                      */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
pushd %~dp0
setlocal

rem take over command line parameters
set BaseDir=%~1
set Hostname=%2
set Username=%3
set Password=%4
set Port=%5

rem check if base directory is defined
if not defined BaseDir (
  set Err=parameter error - caller did not provide base directory
  set OCP_ErrorLevel=10
  goto Error
)
rem check if hostname is defined
if not defined Hostname (
  set Err=parameter error - caller did not provide hostname
  set OCP_ErrorLevel=10
  goto Error
)
rem check if username is defined
if not defined Username (
  set Err=parameter error - caller did not provide username
  set OCP_ErrorLevel=10
  goto Error
)
rem check if password is defined
if not defined Password (
  set Err=parameter error - caller did not provide password
  set OCP_ErrorLevel=10
  goto Error
)
rem check if port is defined
if not defined Port (
  set Err=parameter error - caller did not provide port
  set OCP_ErrorLevel=10
  goto Error
)

rem check if we have to install the app
rem OCPENV_DEPLOY_LicServerStd=True/False
if defined OCPENV_DEPLOY_LicServerStd (
  if /i not "%OCPENV_DEPLOY_LicServerStd%"=="True" (
    set OCPENV_DEPLOY_LicServerStd=)
)

set OCP_ErrorLevel=0

if not defined OCPENV_DEPLOY_LicServerStd goto End

rem call powershell script for installing app
powershell -NoLogo -ExecutionPolicy ByPass -NoProfile -File ".\InstallSnap.ps1" -AppDir "%BaseDir%..\..\Std\LicServerCxa" -Hostname %Hostname% -Username %Username% -Passwrd %Password% -Port %Port%
if errorlevel 1 (
  set OCP_ErrorLevel=1
  pause
)

goto End

:Error
call .\ErrorOutput.Bat "%Err%" %OCP_ErrorLevel% "%0" 
goto End

:End
endlocal & set OCP_ErrorLevel=%OCP_ErrorLevel%
popd

rem transfer error level to caller
exit /B %OCP_ErrorLevel%
