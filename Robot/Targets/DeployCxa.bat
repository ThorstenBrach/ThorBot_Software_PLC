@echo off
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   DeployCxa.Bat                                        */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *    Date          :   13.11.2024                                           */
rem *    Version       :   V1.0                                                 */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - Deploys Nexeed Automation Control plus application to ctrlX          */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    parameters : %1 - optional : configuration file (*.nxhc or *.nxdc)     */
rem *                                                                           */
rem *    errorlevel :  0   - command finished with success                      */
rem *                  <>0 - command finished with error                        */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Moduleversions                                                         */
rem *    - V1.00  13.11.2024                                                    */
rem *      initial version                                                      */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */

rem check for ampersand
rem we need this because deployment does not work with an ampersand in path
echo "%~dp0" | find "&"
if %errorlevel% EQU 0 (
  cls
  echo ****************************************************************
  echo Your project path contains at least one ampersand ^(^&^) :
  echo.
  echo "%~dp0"
  echo.
  echo The deploy batches do not work with an ampersand due
  echo to the special meaning in console interpreter.
  echo Please remove or replace all ampersands in your project path.
  echo ****************************************************************
  pause
  exit /b 1
)

pushd %~dp0

rem set this variable to 1 to enable debugging/logging of robocopy commands
set OCPENV_DEPLOY_DEBUG=0

rem timeout for stopping interactive processes in seconds
set OCPENV_DEPLOY_STOPPROCESS_TIMEOUT=60
rem timeout for installing/uninstalling services in seconds
set OCPENV_DEPLOY_SERVICE_TIMEOUT=120

rem debugging/logging files
set OCPENV_DEPLOY_DEBUG_LOGBATCH=%~dp0LogDeploy\Batchlog.txt
set OCPENV_DEPLOY_DEBUG_LOGROBO=%~dp0LogDeploy\Robolog.txt

rem prepare debugging/logging output
if %OCPENV_DEPLOY_DEBUG% NEQ 1 goto NoDebug
rd "%~dp0LogDeploy" /s /q
md "%~dp0LogDeploy"

echo ******************************* >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
echo %DATE% %TIME%>>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
echo %~dp0>>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
echo ******************************* >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"

set OCPENV_DEPLOY_ROBOCOPY=%OCPENV_DEPLOY_ROBOCOPY_DEB%
:NoDebug

rem variables for powershell deploy scripts
set OCPENV_DEPLOY_POWERSHELL_EXE=powershell
rem set OCPENV_DEPLOY_POWERSHELL_EXE=pwsh
set OCPENV_DEPLOY_POWERSHELL_VERBOSE=1
rem set OCPENV_DEPLOY_POWERSHELL_DEBUG=1
rem set OCPENV_DEPLOY_POWERSHELL_BYPASS=1

rem application name for certificate
set OCPENV_DEPLOY_CERTAPPNAME="ControlPlusStudio(RAT)"

rem check development system environment
if not exist ".\..\..\Std\Tools\NxTargetUtils" (
  echo.
  echo Error .\..\..\Std\Tools\NxTargetUtils directory is missing.
  pause
  exit /b 1
)
call .\..\..\Std\Tools\NxTargetUtils\CheckDevelopmentEnvironment.Bat
if errorlevel 1 goto End

rem get host configuration (*.nxhc file)
call .\..\..\Std\Tools\NxTargetUtils\GetHostConfiguration.Bat "%~dp0" OCPENV_CONNECT_ "%~dpnx1"
if errorlevel 1 goto End

rem get deploy configuration  (*.nxdc file)
call .\..\..\Std\Tools\NxTargetUtils\GetDeployConfiguration.Bat "%OCPENV_CONNECT_BaseDir%" OCPENV_DEPLOY_ "%~dpnx1"
if errorlevel 1 goto End

rem call DeployStdCxa
call .\..\..\Std\Tools\NxTargetUtils\DeployStdCxa.Bat "%OCPENV_CONNECT_BaseDir%" %OCPENV_CONNECT_Hostname% %OCPENV_CONNECT_Username% %OCPENV_CONNECT_Password% %OCPENV_CONNECT_Port%
if errorlevel 1 goto End

:End

rem build variables file
rem set OCPENV_ >.\DeployVars.Txt
popd

