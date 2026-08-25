rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   DeployConditionMonitoringStd.Bat                     */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *    Date          :   26.11.2021                                           */
rem *    Version       :   V2.01                                                */
rem *    Author        :   dea1fe, car2fe                                       */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - deploys OpCon ConditionMonitoring to target system                   */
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
rem *    - V2.01  26.11.2021 - car2fe                                           */
rem *      replaced OES with CpStudio                                           */
rem *    - V2.00  30.06.2020 - car2fe                                           */
rem *      switch to Nexeed environment                                         */
rem *        Opcon.RAT -> Nexeed.RAT                                            */
rem *    - V1.00  24.03.2015 - pib2fe                                           */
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

rem check if we have to deploy ConditionMonitoring standard files
rem OCPENV_DEPLOY_ConditionMonitoringStd=True/False
if defined OCPENV_DEPLOY_ConditionMonitoringStd (
  if /i "%OCPENV_DEPLOY_ConditionMonitoringStd%"=="True" (
    set Uninstall=True
  ) else (set OCPENV_DEPLOY_ConditionMonitoringStd=)
)

rem check if we have to deploy ConditionMonitoring configuration files
rem OCPENV_DEPLOY_ConditionMonitoringConfig=True
if defined OCPENV_DEPLOY_ConditionMonitoringConfig (
  if /i "%OCPENV_DEPLOY_ConditionMonitoringConfig%"=="True" (
    rem uninstall is not required, ConditionMonitoring triggers on changed configuration
  ) else (set OCPENV_DEPLOY_ConditionMonitoringConfig=)
)

rem common used vars
set Name=ConditionMonitoring
set Executable=%OCPENV_TARGET_OPCON_APP_PATH%\ConditionMonitoring\OpCon.MES.CMControl.ServiceHost.exe

rem uninstall ConditionMonitoring
if not defined Uninstall goto SkipUninstall
echo.
echo *******************************************************************************
echo uninstalling %Name%
echo *******************************************************************************
  call .\_serviceUninstall.Bat %OCPENV_CONNECT_Hostname% %OCPENV_CONNECT_Username% %OCPENV_CONNECT_Password% "%Executable%" %OCPENV_DEPLOY_SERVICE_TIMEOUT%
  if %OCP_ErrorLevel% geq 1 goto End
:SkipUninstall

rem cleanup all files
if defined OCPENV_DEPLOY_ConditionMonitoringStd        call :StdCleanup
if %OCP_ErrorLevel% geq 1 goto Error
if defined OCPENV_DEPLOY_ConditionMonitoringConfig     call :CfgCleanup
if %OCP_ErrorLevel% geq 1 goto Error

rem deploy all files
if defined OCPENV_DEPLOY_ConditionMonitoringStd        call :StdDeploy
if %OCP_ErrorLevel% geq 1 goto Error
if defined OCPENV_DEPLOY_ConditionMonitoringConfig     call :CfgDeploy
if %OCP_ErrorLevel% geq 1 goto Error

rem install ConditionMonitoring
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

echo.
echo *******************************************************************************
echo checking database %Name%
echo *******************************************************************************

if defined OCPENV_DEPLOY_RAT_LEGACY (
  .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:20 /User:Privileged /Command:"cmd /c %OCPENV_TARGET_OPCON_APP_PATH%\ConditionMonitoring\Database\Database.cmd"
) else (
  .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:20 /User:Privileged /Command:"cmd /c %OCPENV_TARGET_OPCON_APP_PATH%\ConditionMonitoring\Database\Database.cmd" /Function:RunProcess /AppName:%OCPENV_DEPLOY_CERTAPPNAME%
)
if errorlevel 1 set OCP_ErrorLevel=%ERRORLEVEL%

echo.
echo *******************************************************************************
echo checking environment
echo *******************************************************************************

if defined OCPENV_DEPLOY_RAT_LEGACY (
  .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:20 /User:Privileged /Command:"cmd /c %OCPENV_TARGET_OPCON_APP_PATH%\ConditionMonitoring\Config\InitializeConfig.cmd"
) else (
  .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:20 /User:Privileged /Command:"cmd /c %OCPENV_TARGET_OPCON_APP_PATH%\ConditionMonitoring\Config\InitializeConfig.cmd" /Function:RunProcess /AppName:%OCPENV_DEPLOY_CERTAPPNAME%
)
if errorlevel 1 set OCP_ErrorLevel=%ERRORLEVEL%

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
set TargetFolder=\\%Hostname%\OpconApp$\ConditionMonitoring\ConfigOpcUa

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
set TargetFolder=\\%Hostname%\OpconApp$\ConditionMonitoring\ConfigOpcUa
set SourceFolder=%BaseDir%..\ConditionMonitoring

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
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "%TargetFolder%" *.xml %OCPENV_DEPLOY_ROBOCOPY% 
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
set TargetFolder=\\%Hostname%\OpconApp$\ConditionMonitoring

echo.
echo *******************************************************************************
echo cleaning up %Name% standard files
echo *******************************************************************************

rd /s /q "%TargetFolder%\OPCON_Legal"                                     2>NUL
rd /s /q "%TargetFolder%\AlarmComponents"                                 2>NUL
rd /s /q "%TargetFolder%\Foundation"                                      2>NUL
rd /s /q "%TargetFolder%\Config"                                          2>NUL
rd /s /q "%TargetFolder%\AppConfig"                                       2>NUL
rd /s /q "%TargetFolder%\Database"                                        2>NUL
rd /s /q "%TargetFolder%\Tools"                                           2>NUL
del /q "%TargetFolder%\*.Dll"                                             2>NUL
del /q "%TargetFolder%\*.Exe"                                             2>NUL
del /q "%TargetFolder%\*.config"                                          2>NUL
del /q "%TargetFolder%\*.xml"                                             2>NUL
del /q "%TargetFolder%\*.json"                                            2>NUL
goto :EOF

:StdDeploy
set TargetFolder=\\%Hostname%\OpconApp$\ConditionMonitoring
set SourceFolder=%BaseDir%..\..\Std\ConditionMonitoring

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
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "%TargetFolder%" *.Exe *.Dll *.config *.xml *.json %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

rem create folder on target
if not exist %TargetFolder%\AlarmComponents md %TargetFolder%\AlarmComponents

rem check if AlarmComponents folder is present  
if not exist "%SourceFolder%\AlarmComponents" goto :EOF

rem copy AlarmComponents folder
set Command=%systemroot%\system32\robocopy "%SourceFolder%\AlarmComponents" "%TargetFolder%\AlarmComponents" *.* %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

rem copy of Foundation (from CM V2.5)
if not exist "%SourceFolder%\Foundation" goto :SkipFoundation

rem create folder on target
if not exist %TargetFolder%\Foundation md %TargetFolder%\Foundation

rem copy Foundation folder
set Command=%systemroot%\system32\robocopy "%SourceFolder%\Foundation" "%TargetFolder%\Foundation" *.* %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)
:SkipFoundation

rem create folder on target
if not exist %TargetFolder%\Config md %TargetFolder%\Config

rem check if Config folder is present  
if not exist "%SourceFolder%\Config" goto :EOF

rem copy Config folder
set Command=%systemroot%\system32\robocopy "%SourceFolder%\Config" "%TargetFolder%\Config" *.* %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

rem copy of Hmi AppConfiguration (optional)
if not exist "%SourceFolder%\AppConfigurations" goto :SkipAppConfigurations

set HmiFolder=\\%Hostname%\OpconApp$\HMI
rem create folder on target
if not exist %HmiFolder%\RuntimeConfig\AppConfigurations md %HmiFolder%\RuntimeConfig\AppConfigurations

rem copy AppConfig folder (copy files only if not exist on target)
set Command=%systemroot%\system32\robocopy "%SourceFolder%\AppConfigurations" "%HmiFolder%\RuntimeConfig\AppConfigurations" *.xml /XC /XN /XO
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)
:SkipAppConfigurations

rem create folder on target
if not exist %TargetFolder%\Database md %TargetFolder%\Database

rem check if Database folder is present  
if not exist "%SourceFolder%\Database" goto :EOF

rem copy Database folder
set Command=%systemroot%\system32\robocopy "%SourceFolder%\Database" "%TargetFolder%\Database" *.* %OCPENV_DEPLOY_ROBOCOPY% /lev:2 /s
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

rem create folder on target
if not exist %TargetFolder%\Tools md %TargetFolder%\Tools

rem check if Tools folder is present  
if not exist "%SourceFolder%\Tools" goto :EOF

rem copy Tools folder
set Command=%systemroot%\system32\robocopy "%SourceFolder%\Tools" "%TargetFolder%\Tools" *.* %OCPENV_DEPLOY_ROBOCOPY% /lev:3 /s
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

rem create folder on target
if not exist %TargetFolder%\OPCON_Legal md %TargetFolder%\OPCON_Legal

rem check if OPCON_Legal folder is present  
if not exist "%SourceFolder%\OPCON_Legal" goto :EOF

rem copy OPCON_Legal folder
set Command=%systemroot%\system32\robocopy "%SourceFolder%\OPCON_Legal" "%TargetFolder%\OPCON_Legal" *.* %OCPENV_DEPLOY_ROBOCOPY%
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
