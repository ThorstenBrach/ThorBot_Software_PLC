@echo off
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *     Copyright (c) 2014-2024 Robert Bosch Manufacturing Solutions GmbH     */
rem *     All rights reserved.                                                  */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   DeployStd.Bat                                        */
rem *    Project       :   OpCon plus standard batch                            */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - dispatcher for all runtime extension deploy scripts                  */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    parameters   %1 - base directory (station root)                        */
rem *                 %2 - hostname                                             */
rem *                 %3 - username                                             */
rem *                 %4 - password                                             */
rem *                                                                           */
rem *    errorlevel :  0 - command finished with success                        */
rem *                 10 - caller did not provide argument                      */
rem *           other<>0 - command finished with error                          */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Moduleversions                                                         */
rem *    - V1.50  17.12.2024 - car2fe                                           */
rem *        added call for powershell deployment                               */
rem *    - V1.40  21.10.2020 - vsa1fe                                           */
rem *        added security manager deployment                                  */
rem *    - V1.30  05.10.2020 - wiz1fe                                           */
rem *        added machine hub deployment                                       */
rem *    - V1.20  17.07.2020 - car2fe                                           */
rem *        added license server deployment                                    */
rem *    - V1.10  02.03.2017 - car2fe                                           */
rem *      added QCD deployment                                                 */
rem *    - V1.00  24.03.2015 - dea1fe                                           */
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

if "%OCPENV_DEPLOY_POWERSHELL_BYPASS%"=="1" goto RunBatches
%OCPENV_DEPLOY_POWERSHELL_EXE% -NoLogo -ExecutionPolicy ByPass -NoProfile -File ".\DeployStd.ps1"
if errorlevel 1 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCP_ErrorLevel% geq 1 (
  set Err=Deploy script returned error
  goto Error
)
goto End
:RunBatches

rem deploy LLS - must be first, the following applications may depend on it
call DeployLicServerStd.Bat "%BaseDir%" %Hostname% %Username% %Password%
if errorlevel 1 goto End

rem deploy QCD
call DeployQcdStd.Bat "%BaseDir%" %Hostname% %Username% %Password%
if errorlevel 1 goto End

rem deploy HMI
call DeployHmiStd.Bat "%BaseDir%" %Hostname% %Username% %Password%
if errorlevel 1 goto End

rem deploy Event Recorder
call DeployEventRecorderStd.Bat "%BaseDir%" %Hostname% %Username% %Password%
if errorlevel 1 goto End

rem deploy DataSetAccess
call DeployDataSetAccessStd.Bat "%BaseDir%" %Hostname% %Username% %Password%
if errorlevel 1 goto End

rem deploy SecurityManager
call DeploySecurityManagerStd.Bat "%BaseDir%" %Hostname% %Username% %Password%
if errorlevel 1 goto End

rem deploy CycleTimeAssist
call DeployCtaStd.Bat "%BaseDir%" %Hostname% %Username% %Password%
if errorlevel 1 goto End

rem deploy PartCounter
call DeployPartCounterStd.Bat "%BaseDir%" %Hostname% %Username% %Password%
if errorlevel 1 goto End

rem deploy ShiftManager
call DeployShiftManagerStd.Bat "%BaseDir%" %Hostname% %Username% %Password%
if errorlevel 1 goto End

rem deploy ConditionMonitoring
call DeployConditionMonitoringStd.Bat "%BaseDir%" %Hostname% %Username% %Password%
if errorlevel 1 goto End

rem deploy MachineHub
call DeployMachineHubStd.Bat "%BaseDir%" %Hostname% %Username% %Password%
if errorlevel 1 goto End

goto :End

:Error
call .\ErrorOutput.Bat "%Err%" %OCP_ErrorLevel% "%0" 
goto End

:End
endlocal & set OCP_ErrorLevel=%OCP_ErrorLevel%
popd

rem transfer error level to caller
exit /B %OCP_ErrorLevel%
