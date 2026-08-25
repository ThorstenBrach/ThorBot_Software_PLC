@echo off
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *     Copyright (c) 2014-2024 Robert Bosch Manufacturing Solutions GmbH     */
rem *     All rights reserved.                                                  */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   Deploy.Bat                                           */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - Deploys Nexeed Automation Control plus application to target system  */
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
rem *    - V2.30  17.12.2024 - car2fe                                           */
rem *      - Added variables for powershell deployment                          */
rem *    - V2.20  19.10.2021 - car2fe                                           */
rem *      - check for ampersand in project path                                */
rem *    - V2.10  30.09.2020 - car2fe                                           */
rem *      - added connection check before deployment                           */
rem *    - V2.00  30.06.2020 - car2fe                                           */
rem *      switch to Nexeed environment                                         */
rem *        opdc -> nxdc                                                       */
rem *        ophc -> nxhc                                                       */
rem *        .\..\..\Std\Tools\TargetUtils -> .\..\..\Std\Tools\NxTargetUtils   */
rem *    - V1.03  09.08.2016 - car2fe                                           */
rem *      added default parameters                                             */
rem *      added debugging preparations                                         */
rem *    - V1.02  24.03.2015 - dea1fe                                           */
rem *      added DeployStd, moved all runtime extension deploy file calls       */
rem *    - V1.01  25.11.2014 - dea1fe                                           */
rem *      added ATD                                                            */
rem *    - V1.00  13.03.2014 - car2fe                                           */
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

rem parameters for robocopy
rem /np             Specifies that the progress of the copying operation [the number of files or directories copied so far] will not be displayed.
rem /ndl            Specifies that directory names are not to be logged.
rem /nfl            Specifies that file names are not to be logged.
rem /njh            Specifies that there is no job header.
rem /njs            Specifies that there is no job summary.
rem /a-:[RASHCNET]  Removes the specified attributes from copied files.
rem /log+:<LogFile> Writes the status output to the log file [appends the output to the existing log file].
rem /z              Copies files in Restart mode.

rem parameters for robocopy (silent mode)
set OCPENV_DEPLOY_ROBOCOPY_SIL=/z /r:5 /w:30 /a-:RSH /np /ndl /nfl /njh /njs

rem parameters for robocopy (debug mode)
set OCPENV_DEPLOY_ROBOCOPY_DEB=/z /r:5 /w:30 /a-:RSH /np /log+:"%OCPENV_DEPLOY_DEBUG_LOGROBO%"

set OCPENV_DEPLOY_ROBOCOPY=%OCPENV_DEPLOY_ROBOCOPY_SIL%

rem uncomment this line for deployment/running commands via legacy RAT service
rem set OCPENV_DEPLOY_RAT_LEGACY=1

rem variables for powershell deploy scripts
set OCPENV_DEPLOY_POWERSHELL_EXE=powershell
rem set OCPENV_DEPLOY_POWERSHELL_EXE=pwsh
rem set OCPENV_DEPLOY_POWERSHELL_VERBOSE=1
rem set OCPENV_DEPLOY_POWERSHELL_DEBUG=1
rem set OCPENV_DEPLOY_POWERSHELL_BYPASS=1

rem application name for certificate
set OCPENV_DEPLOY_CERTAPPNAME="ControlPlusStudio(RAT)"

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

rem connect to target system via IPC$ (initial)
call .\..\..\Std\Tools\NxTargetUtils\IpcConnect.Bat %OCPENV_CONNECT_Hostname% %OCPENV_CONNECT_Username% %OCPENV_CONNECT_Password%
if errorlevel 1 goto End

rem get target configuration (SystemConfig\System.Dat on target)
call .\..\..\Std\Tools\NxTargetUtils\GetTargetConfiguration.Bat %OCPENV_CONNECT_Hostname% OCPENV_TARGET_
if errorlevel 1 goto End

rem check connection to RAT server
call .\..\..\Std\Tools\NxTargetUtils\DeployCheckRatConnection.Bat "%OCPENV_CONNECT_BaseDir%" %OCPENV_CONNECT_Hostname% %OCPENV_CONNECT_Username% %OCPENV_CONNECT_Password%
if errorlevel 1 goto End

rem deploy files for shared drives
call .\..\..\Std\Tools\NxTargetUtils\DeployShareFilesStd.Bat "%OCPENV_CONNECT_BaseDir%" %OCPENV_CONNECT_Hostname% "%OCPENV_CONNECT_Filename%"
if errorlevel 1 goto End

rem call DeployStd
call .\..\..\Std\Tools\NxTargetUtils\DeployStd.Bat "%OCPENV_CONNECT_BaseDir%" %OCPENV_CONNECT_Hostname% %OCPENV_CONNECT_Username% %OCPENV_CONNECT_Password%
if errorlevel 1 goto End

:End

rem disconnect from target system (no matter if error or not)
setlocal
call .\..\..\Std\Tools\NxTargetUtils\IpcDisconnect.Bat %OCPENV_CONNECT_Hostname%
endlocal

rem build variables file
rem set OCPENV_ >.\DeployVars.Txt
popd

