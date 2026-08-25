@echo off
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   DeployStd.Bat                                        */
rem *    Project       :   OpCon plus standard batch                            */
rem *    Date          :   21.10.2020                                           */
rem *    Version       :   V1.40                                                */
rem *    Author        :   vsa1fe                                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - dispatcher for all runtime extension deploy batch files              */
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
rem *    - V1.00  2024-11-11                                                    */
rem *      initial version                                                      */
rem *    - V1.01  2025-02-09                                                    */
rem *      Add DataSetAccess                                                    */
rem *    - V1.02  2025-04-09                                                    */
rem *      Add EventRecorder                                                    */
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
if not defined Port (
  set Port=443
)

if "%OCPENV_DEPLOY_POWERSHELL_BYPASS%"=="1" goto RunBatches
%OCPENV_DEPLOY_POWERSHELL_EXE% -NoLogo -ExecutionPolicy ByPass -NoProfile -File ".\DeployStdCxa.ps1"
if errorlevel 1 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCP_ErrorLevel% geq 1 (
  set Err=Deploy script returned error
  goto Error
)
goto End
:RunBatches

rem deploy LLS - must be first, the following applications may depend on it
call DeployLicServerCxa.Bat "%BaseDir%" %Hostname% %Username% %Password% %Port%
if errorlevel 1 goto End

rem deploy DataSetAccess
call DeployDataSetAccessCxa.Bat "%BaseDir%" %Hostname% %Username% %Password% %Port%
if errorlevel 1 goto End

rem deploy EventRecorder
call DeployEventRecorderCxa.Bat "%BaseDir%" %Hostname% %Username% %Password% %Port%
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
