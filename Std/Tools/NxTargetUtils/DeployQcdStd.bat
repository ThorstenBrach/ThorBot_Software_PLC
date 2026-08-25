rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   DeployQcdStd.Bat                                     */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *    Date          :   30.06.2020                                           */
rem *    Version       :   V2.00                                                */
rem *    Author        :   car2fe                                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - deploys QCD to target system                                         */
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
rem *    - V2.00  30.06.2020 - car2fe                                           */
rem *      switch to Nexeed environment                                         */
rem *        Opcon.RAT -> Nexeed.RAT                                            */
rem *    - V1.00  02.03.2017 - car2fe                                           */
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

rem check if we have to deploy HMI standard files
rem OCPENV_DEPLOY_HmiModuloStd=True/False
if defined OCPENV_DEPLOY_QcdStd (
  if /i "%OCPENV_DEPLOY_QcdStd%"=="True" (
    set StopProcess=True
  ) else (set OCPENV_DEPLOY_QcdStd=)
)

rem stop QCD
if not defined StopProcess goto SkipStop
echo.
echo *******************************************************************************
echo stop QCD
echo *******************************************************************************
  set StartQCD=
  set Executable=%OCPENV_TARGET_OPCON_APP_PATH%\QCD\QcdPlus.Exe
  call .\_interactiveProcessStop.Bat %OCPENV_CONNECT_Hostname% %OCPENV_CONNECT_Username% %OCPENV_CONNECT_Password% %Executable% %OCPENV_DEPLOY_STOPPROCESS_TIMEOUT%
  if %OCP_ErrorLevel% equ 0 set StartProcess=True
  if %OCP_ErrorLevel% equ 1 echo QcdPlus is not started
  if %OCP_ErrorLevel% geq 2 (goto End) else set OCP_ErrorLevel=0
:SkipStop

rem cleanup all files
if defined OCPENV_DEPLOY_QcdStd              call :StandardFilesCleanup
if %OCP_ErrorLevel% geq 1 goto Error

rem deploy all files
if defined OCPENV_DEPLOY_QcdStd              call :StandardFilesDeploy
if %OCP_ErrorLevel% geq 1 goto Error

rem start QCD
if not defined StartProcess goto SkipStart
echo *******************************************************************************
echo restart QCD
echo *******************************************************************************
if defined OCPENV_DEPLOY_RAT_LEGACY (
  .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:60 /User:Active /Command:"cmd /c %OCPENV_TARGET_OPCON_APP_PATH%\StartQcd.Bat"
) else (
  .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:60 /User:Active /Command:"cmd /c %OCPENV_TARGET_OPCON_APP_PATH%\StartQcd.Bat" /Function:RunProcess /AppName:%OCPENV_DEPLOY_CERTAPPNAME%
)
if errorlevel 1 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCP_ErrorLevel% geq 1 goto End
:SkipStart

goto End


rem ***********************************************************************
rem QCD standard files
rem ***********************************************************************
:StandardFilesCleanup
set TargetFolder=\\%Hostname%\OpconApp$\QCD

echo.
echo *******************************************************************************
echo cleaning up QCD standard files
echo *******************************************************************************

rd /s /q "%TargetFolder%\OPCON_Legal"   2>NUL
del /q "%TargetFolder%\*.*"             2>NUL

rem remove start batches
del /q \\%Hostname%\OpconApp$\StartQcd.Bat

goto :EOF

:StandardFilesDeploy
set TargetFolder=\\%Hostname%\OpconApp$\QCD
set SourceFolder=%BaseDir%..\QCD

echo.
echo *******************************************************************************
echo deploying QCD standard files
echo *******************************************************************************

rem create HMI folder on target
if not exist %TargetFolder% md %TargetFolder%

rem check if source folder is present  
setlocal EnableDelayedExpansion
if not exist "!SourceFolder!" (
  set Err=The source folder '!SourceFolder!' does not exist
  set OCP_ErrorLevel=1
  goto :EOF
)
endlocal

rem copy configuration files
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "%TargetFolder%" *.* %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

rem check if OPCON_Legal folder is present  
if not exist "%SourceFolder%\OPCON_Legal" goto :AfterOpconLegal

rem copy OPCON_Legal folder
set Command=%systemroot%\system32\robocopy "%SourceFolder%\OPCON_Legal" "%TargetFolder%\OPCON_Legal" *.* /e %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)
:AfterOpconLegal


rem copy start batch
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "\\%Hostname%\OpconApp$" StartQcd.Bat %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

goto :EOF

:Error
call .\ErrorOutput.Bat "%Err%" %OCP_ErrorLevel% "%0" 
goto End

:End
endlocal & set OCP_ErrorLevel=%OCP_ErrorLevel%
popd

rem transfer error level to caller
exit /B %OCP_ErrorLevel%
