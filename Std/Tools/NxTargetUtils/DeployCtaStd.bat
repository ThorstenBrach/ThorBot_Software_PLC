rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   DeployCtaStd.Bat                                     */
rem *    Project       :   Nexeed Automation standard batch                     */
rem *    Date          :   26.11.2021                                           */
rem *    Version       :   V1.01                                                */
rem *    Author        :   car2fe, dea1fe, ukm2fe                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - deploys CycleTimeAssist to target system                             */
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
rem *    - V1.01  26.11.2021 - car2fe                                           */
rem *      replaced OES with CpStudio                                           */
rem *    - V1.00  10.07.2020 - ukm2fe                                           */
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

rem check if we have to deploy CTA standard files
rem OCPENV_DEPLOY_CtaStd=True/False
if defined OCPENV_DEPLOY_CtaStd (
  if /i "%OCPENV_DEPLOY_CtaStd%"=="True" (
    set Uninstall=True
  ) else (set OCPENV_DEPLOY_CtaStd=)
)

rem check if we have to deploy CTA configuration files
rem OCPENV_DEPLOY_CtaConfig=True
if defined OCPENV_DEPLOY_CtaConfig (
  if /i "%OCPENV_DEPLOY_CtaConfig%"=="True" (
    rem uninstall is not required, CTA triggers on changed configuration
  ) else (set OCPENV_DEPLOY_CtaConfig=)
)

rem common used vars
set Name=CycleTimeAssist
set Executable=%OCPENV_TARGET_OPCON_APP_PATH%\Cta\Bosch.Nexeed.Automation.CycleTimeAssist.exe

rem uninstall CTA
if not defined Uninstall goto SkipUninstall
echo.
echo *******************************************************************************
echo uninstalling %Name%
echo *******************************************************************************
  call .\_serviceUninstall.Bat %OCPENV_CONNECT_Hostname% %OCPENV_CONNECT_Username% %OCPENV_CONNECT_Password% "%Executable%" %OCPENV_DEPLOY_SERVICE_TIMEOUT%
  if %OCP_ErrorLevel% geq 1 goto End
:SkipUninstall

rem cleanup all files
if defined OCPENV_DEPLOY_CtaStd        call :StdCleanup
if %OCP_ErrorLevel% geq 1 goto Error
if defined OCPENV_DEPLOY_CtaConfig     call :CfgCleanup
if %OCP_ErrorLevel% geq 1 goto Error

rem deploy all files
if defined OCPENV_DEPLOY_CtaStd        call :StdDeploy
if %OCP_ErrorLevel% geq 1 goto Error
if defined OCPENV_DEPLOY_CtaConfig     call :CfgDeploy
if %OCP_ErrorLevel% geq 1 goto Error

rem install CTA
if not defined Uninstall goto SkipInstall
echo *******************************************************************************
echo starting SQL server
echo *******************************************************************************
call .\_serviceActivate.Bat %OCPENV_CONNECT_Hostname% %OCPENV_CONNECT_Username% %OCPENV_CONNECT_Password% "mssql$sqlexpress"
set OCP_ErrorLevel=%ERRORLEVEL%
if %OCP_ErrorLevel% GEQ 20000 goto Error2
if %OCP_ErrorLevel% equ 2 (
  echo.
  echo.
.\cecho {0C}***************************************************************** {\n}{default}
.\cecho {0C}                                                                  {\n}{default}
.\cecho {0C}SQL Server is not installed on your target system.                {\n}{default}
.\cecho {0C}                                                                  {\n}{default}
.\cecho {0A}Please update your target system with an image V1.7 or newer or   {\n}{default}
.\cecho {0A}run actual QFE's from OpCon server on your target system.         {\n}{default}
.\cecho {0C}                                                                  {\n}{default}
.\cecho {0C}***************************************************************** {\n}{default}
  echo.
  pause
)
if %OCP_ErrorLevel% geq 1 goto End

echo *******************************************************************************
echo installing %Name%
echo *******************************************************************************
call .\_serviceInstall.Bat %OCPENV_CONNECT_Hostname% %OCPENV_CONNECT_Username% %OCPENV_CONNECT_Password% "%Executable%" %OCPENV_DEPLOY_SERVICE_TIMEOUT%
if %OCP_ErrorLevel% geq 1 goto End
:SkipInstall

goto End

rem ***********************************************************************
rem configuration files
rem ***********************************************************************
:CfgCleanup
set TargetFolder=\\%Hostname%\OpconApp$\Cta\Config

echo.
echo *******************************************************************************
echo cleaning up %Name% configuration files
echo *******************************************************************************

rem check if target folder is present  
if not exist "%TargetFolder%" (
  goto :EOF
)

del /q "%TargetFolder%\Cta.xml" 2>NUL
goto :EOF

:CfgDeploy
set TargetFolder=\\%Hostname%\OpconApp$\Cta\Config
set SourceFolder=%BaseDir%..\Cta

echo.
echo *******************************************************************************
echo deploying %Name% configuration files
echo *******************************************************************************

rem create folder on target
if not exist %TargetFolder% md %TargetFolder%

rem check if source folder is present
if exist "%SourceFolder%" goto SkipError1
set Err=The source folder '%SourceFolder%' does not exist (CpStudio Export/Configuration missing ?)
set OCP_ErrorLevel=1
goto :EOF
:SkipError1

rem copy configuration files
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "%TargetFolder%" Cta.xml %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)
goto :EOF

rem ***********************************************************************
rem standard files
rem ***********************************************************************
:StdCleanup
set TargetFolder=\\%Hostname%\OpconApp$\Cta

echo.
echo *******************************************************************************
echo cleaning up %Name% standard files
echo *******************************************************************************

rd /s /q "%TargetFolder%\OPCON_Legal"                                     2>NUL
del /q "%TargetFolder%\*.Dll"                                             2>NUL
del /q "%TargetFolder%\*.Exe"                                             2>NUL
del /q "%TargetFolder%\*.config"                                          2>NUL
del /q "%TargetFolder%\*.xml"                                             2>NUL

goto :EOF

:StdDeploy
set TargetFolder=\\%Hostname%\OpconApp$\Cta
set SourceFolder=%BaseDir%..\..\Std\Cta

echo.
echo *******************************************************************************
echo deploying %Name% standard files
echo *******************************************************************************

rem create folder on target
if not exist %TargetFolder% md %TargetFolder%

rem check if source folder is present  
if exist "%SourceFolder%" goto SkipError2
set Err=The source folder '%SourceFolder%' does not exist
set OCP_ErrorLevel=1
goto :EOF
:SkipError2

rem copy standard files
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "%TargetFolder%" *.Exe *.Dll *.config *.xml %OCPENV_DEPLOY_ROBOCOPY%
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

goto :EOF

:Error
call .\ErrorOutput.Bat "%Err%" %OCP_ErrorLevel% "%0" 
goto End

:End
endlocal & set OCP_ErrorLevel=%OCP_ErrorLevel%
popd

rem transfer error level to caller
exit /B %OCP_ErrorLevel%
