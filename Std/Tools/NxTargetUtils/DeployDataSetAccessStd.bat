rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   DeployDataSetAccessStd.Bat                           */
rem *    Project       :   OpCon plus standard batch                            */
rem *    Date          :   26.11.2021                                           */
rem *    Version       :   V1.01                                                */
rem *    Author        :   ukm2fe, car2fe                                       */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - deploys DataSetAccess to target system                               */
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
rem *    - V1.00  16.07.2018 - ukm2fe                                           */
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

rem check if we have to deploy DataSetAccess standard files
rem OCPENV_DEPLOY_DataSetAccessStd=True/False
if defined OCPENV_DEPLOY_DataSetAccessStd (
  if /i "%OCPENV_DEPLOY_DataSetAccessStd%"=="True" (
    set Uninstall=True
  ) else (set OCPENV_DEPLOY_DataSetAccessStd=)
)

rem check if we have to deploy DataSetAccess configuration files
rem OCPENV_DEPLOY_DataSetAccessConfig=True/False
if defined OCPENV_DEPLOY_DataSetAccessConfig (
  if /i "%OCPENV_DEPLOY_DataSetAccessConfig%"=="True" (
    rem check if we have to clean up all configuration folders only if 
    rem OCPENV_DEPLOY_DataSetAccessCleanup=True/False
    if defined OCPENV_DEPLOY_DataSetAccessCleanup (
      if /i not "%OCPENV_DEPLOY_DataSetAccessCleanup%"=="True" (
        set OCPENV_DEPLOY_DataSetAccessCleanup=
      )
    )
    rem uninstall is not required,  triggers on changed configuration
  ) else (
    set OCPENV_DEPLOY_DataSetAccessConfig=
    set OCPENV_DEPLOY_DataSetAccessCleanup=
  )
)

rem common used vars
set Name=Opcon.DataSetAccess
set Executable=%OCPENV_TARGET_OPCON_APP_PATH%\DataSetAccess\Opcon.DataSetAccess.exe

rem uninstall DataSetAccess
if not defined Uninstall goto SkipUninstall
echo.
echo *******************************************************************************
echo uninstalling %Name%
echo *******************************************************************************
  call .\_serviceUninstall.Bat %OCPENV_CONNECT_Hostname% %OCPENV_CONNECT_Username% %OCPENV_CONNECT_Password% "%Executable%" %OCPENV_DEPLOY_SERVICE_TIMEOUT%
  if %OCP_ErrorLevel% geq 1 goto End
:SkipUninstall

rem cleanup all files
if defined OCPENV_DEPLOY_DataSetAccessStd        call :StdCleanup
if %OCP_ErrorLevel% geq 1 goto Error
if defined OCPENV_DEPLOY_DataSetAccessCleanup    call :CfgCleanup
if %OCP_ErrorLevel% geq 1 goto Error

rem deploy all files
if defined OCPENV_DEPLOY_DataSetAccessStd        call :StdDeploy
if %OCP_ErrorLevel% geq 1 goto Error
if defined OCPENV_DEPLOY_DataSetAccessConfig     call :CfgDeploy
if %OCP_ErrorLevel% geq 1 goto Error

rem install DataSetAccess
if not defined Uninstall goto SkipInstall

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
set TargetFolder=\\%Hostname%\OpconApp$\DataSetAccess

echo.
echo *******************************************************************************
echo cleaning up %Name% configuration files
echo *******************************************************************************

rem check if Config folder is present  
if not exist "%TargetFolder%\Config" (
  goto :EOF
)

rem completely remove DataSetAccess\Config folder
rd /s /q "%TargetFolder%\Config"

goto :EOF

:CfgDeploy
set TargetFolder=\\%Hostname%\OpconApp$\DataSetAccess
set SourceFolder=%BaseDir%..\DataSetAccess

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
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "%TargetFolder%" Config.xml /s %OCPENV_DEPLOY_ROBOCOPY%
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
set TargetFolder=\\%Hostname%\OpconApp$\DataSetAccess

echo.
echo *******************************************************************************
echo cleaning up %Name% standard files
echo *******************************************************************************

rd /s /q "%TargetFolder%\NexeedLegal"                                     2>NUL
del /q "%TargetFolder%\*.Dll"                                             2>NUL
del /q "%TargetFolder%\*.Exe"                                             2>NUL
del /q "%TargetFolder%\*.config"                                          2>NUL
del /q "%TargetFolder%\*.xml"                                             2>NUL
del /q "%TargetFolder%\*.manifest"                                        2>NUL

goto :EOF

:StdDeploy
set TargetFolder=\\%Hostname%\OpconApp$\DataSetAccess
set SourceFolder=%BaseDir%..\..\Std\DataSetAccess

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
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "%TargetFolder%" *.Exe *.Dll *.config *.xml *.manifest %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

rem check if NexeedLegal folder is present  
if not exist "%SourceFolder%\NexeedLegal" goto :AfterNexeedLegal"

rem copy NexeedLegal folder
set Command=%systemroot%\system32\robocopy "%SourceFolder%\NexeedLegal" "%TargetFolder%\NexeedLegal" *.* /e %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)
:AfterNexeedLegal

goto :EOF

:Error
call .\ErrorOutput.Bat "%Err%" %OCP_ErrorLevel% "%0" 
goto End

:End
endlocal & set OCP_ErrorLevel=%OCP_ErrorLevel%
popd

rem transfer error level to caller
exit /B %OCP_ErrorLevel%
