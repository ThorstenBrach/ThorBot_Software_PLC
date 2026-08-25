rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   DeployMachineHubStd.Bat                  		        */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *    Date          :   21.06.2022                                           */
rem *    Version       :   V1.02                                                */
rem *    Author        :   wiz1fe, car2fe                                       */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - deploys MachineHub to target system                                  */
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
rem *    - V1.02  21.06.2022 - wiz1fe                                           */
rem *      deploy oss files (rename to NexeedLegal)                             */
rem *      deploy angular files (wwwroot folder)                                */
rem *    - V1.01  26.11.2021 - car2fe                                           */
rem *      replaced OES with CpStudio                                           */
rem *    - V1.00  10.09.2020 - wiz1fe                                           */
rem *      initial version				                           		        */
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

rem check if we have to deploy MachineHub standard files

if defined OCPENV_DEPLOY_MachineHubStd (
  if /i "%OCPENV_DEPLOY_MachineHubStd%"=="True" (
    set Uninstall=True
  ) else (set OCPENV_DEPLOY_MachineHubStd=)
)

rem check if we have to deploy MachineHub configuration files

if defined OCPENV_DEPLOY_MachineHubConfig (
  if /i "%OCPENV_DEPLOY_MachineHubConfig%"=="True" (
     rem uninstall is not required, MachineHub triggers on changed configuration
   ) else (set OCPENV_DEPLOY_MachineHubConfig=)
 )
rem common used vars
set Name=MachineHub
set Executable=%OCPENV_TARGET_OPCON_APP_PATH%\MachineHub\Service\Bosch.Nexeed.Automation.MachineHub.Rest.Api.exe

rem uninstall Machine Hub
if not defined Uninstall goto SkipUninstall
echo.
echo *******************************************************************************
echo uninstalling %Name%
echo *******************************************************************************
   call .\_serviceUninstall.Bat %OCPENV_CONNECT_Hostname% %OCPENV_CONNECT_Username% %OCPENV_CONNECT_Password% "%Executable%" %OCPENV_DEPLOY_SERVICE_TIMEOUT%
   if %OCP_ErrorLevel% geq 1 goto End
:SkipUninstall

rem cleanup all files

if defined OCPENV_DEPLOY_MachineHubStd          call :StdCleanup
if %OCP_ErrorLevel% geq 1 goto Error
if defined OCPENV_DEPLOY_MachineHubConfig       call :CfgCleanup
if %OCP_ErrorLevel% geq 1 goto Error

rem deploy all files
if defined OCPENV_DEPLOY_MachineHubStd          call :StdDeploy
if %OCP_ErrorLevel% geq 1 goto Error
if defined OCPENV_DEPLOY_MachineHubConfig       call :CfgDeploy
if %OCP_ErrorLevel% geq 1 goto Error

rem install MachineHub
if not defined Uninstall goto SkipInstall

echo *******************************************************************************
echo installing %Name%
echo *******************************************************************************
call .\_serviceInstall.Bat %OCPENV_CONNECT_Hostname% %OCPENV_CONNECT_Username% %OCPENV_CONNECT_Password% "%Executable%" %OCPENV_DEPLOY_SERVICE_TIMEOUT%
if %OCP_ErrorLevel% geq 1 goto End
:SkipInstall

goto End


rem ***********************************************************************
rem cleanup configuration files
rem ***********************************************************************
:CfgCleanup
set TargetFolder=\\%Hostname%\OpconApp$\MachineHub\Config

echo.
echo *******************************************************************************
echo cleaning up %Name% configuration files
echo *******************************************************************************

rem check if target folder is present  
if not exist "%TargetFolder%" (
  goto :EOF
)
del /q "%TargetFolder%\*.xml" 2>NUL

goto :EOF

:CfgDeploy
set SourceFolder=%BaseDir%..\MachineHub
set TargetFolder=\\%Hostname%\OpconApp$\MachineHub\Config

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
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "%TargetFolder%" *.xml *.json %OCPENV_DEPLOY_ROBOCOPY%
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
set TargetFolder=\\%Hostname%\OpconApp$\MachineHub

echo.
echo *******************************************************************************
echo cleaning up %Name% standard files
echo *******************************************************************************

rd /s /q "%TargetFolder%\Nexeed_Legal" 2>NUL

del /q "%TargetFolder%\*.Dll"         2>NUL
del /q "%TargetFolder%\*.Exe"         2>NUL
del /q "%TargetFolder%\*.json"        2>NUL
del /q "%TargetFolder%\*.XML"         2>NUL
goto :EOF

:StdDeploy
set TargetFolder=\\%Hostname%\OpconApp$\MachineHub\Service
set SourceFolder=%BaseDir%..\..\Std\MachineHub\Service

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
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "%TargetFolder%" *.Exe *.Dll *.config *.json *.md *.pdb %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

rem check if Nexeed_Legal folder is present  
if not exist "%SourceFolder%\NexeedLegal" goto :Skip_Nexeed_Legal

rem copy Nexeed_Legal folder
set Command=%systemroot%\system32\robocopy "%SourceFolder%\NexeedLegal" "%TargetFolder%\Nexeed_Legal" *.* %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

: Skip_Nexeed_Legal

rem check if wwwroot folder is present  
if not exist "%SourceFolder%\wwwroot" goto :Skip_wwwroot

rem copy wwwroot folder
set Command=%systemroot%\system32\robocopy "%SourceFolder%\wwwroot" "%TargetFolder%\wwwroot" *.* /e %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

: Skip_wwwroot

set TargetFolder=\\%Hostname%\OpconApp$\MachineHub\Plugins
set SourceFolder=%BaseDir%..\..\Std\MachineHub\Plugins

echo "%TargetFolder%"
echo "%SourceFolder%"

rem create folder on target
if not exist %TargetFolder% md %TargetFolder%

rem check if MachineHub folder is present  
if not exist "%SourceFolder%" goto :Skip_MachineHub_Plugins

rem copy MachineHub Plugins folder
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "%TargetFolder%" *.* %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

: Skip_MachineHub_Plugins

goto :EOF

:Error
call .\ErrorOutput.Bat "%Err%" %OCP_ErrorLevel% "%0" 
goto End

:Error2
call .\ErrorOutput.Bat "please refer console message above" %OCP_ErrorLevel% "%0" 
goto End

:End
endlocal & set OCP_ErrorLevel=%OCP_ErrorLevel%
popd

rem transfer error level to caller
exit /B %OCP_ErrorLevel%
