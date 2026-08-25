rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   DeployPcdAccess.Bat                                  */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *    Date          :   26.11.2021                                           */
rem *    Version       :   V2.01                                                */
rem *    Author        :   roh6fe, dea1fe, car2fe                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - deploys PcdAccess to target system                                   */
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
rem *    - V1.20  10.08.2016 - car2fe                                           */
rem *      parameters for robocopy from environment variable                    */
rem *      timeout for stopping process from environment variable               */
rem *      added debugging info                                                 */
rem *      errorlevel check robocopy from GEQ 9 -> GEQ 4                        */
rem *    - V1.10  08.06.2016 - car2fe                                           */
rem *      batch did not work with parentheses in path                          */
rem *      batch did not work if path environment variable is corrupted         */
rem *    - V1.01  08.12.2015 - dea1fe                                           */
rem *      added copy of OPCON_Legal folder                                     */
rem *    - V1.00  18.07.2014 - roh6fe                                           */
rem *      initial version based on DeployDatAccess.bat V1.00                   */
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

rem check if we have to deploy PcdAccess standard files
rem OCPENV_DEPLOY_PcdAccessStd=True/False
if defined OCPENV_DEPLOY_PcdAccessStd (
  if /i "%OCPENV_DEPLOY_PcdAccessStd%"=="True" (
    set StopProcess=True
  ) else (set OCPENV_DEPLOY_PcdAccessStd=)
)

rem check if we have to deploy PcdAccess configuration files
rem OCPENV_DEPLOY_PcdAccessConfig=True/False
if defined OCPENV_DEPLOY_PcdAccessConfig (
  if /i "%OCPENV_DEPLOY_PcdAccessConfig%"=="True" (
    rem stopping is not required, PcdAccess triggers on changed configuration
  ) else (set OCPENV_DEPLOY_PcdAccessConfig=)
)

rem common used vars
set Name=PcdAccess
set Executable=%OCPENV_TARGET_OPCON_APP_PATH%\PcdAccess\OpCon.PcdAccess.exe

rem stop executable
if not defined StopProcess goto SkipStop
echo.
echo *******************************************************************************
echo stop %Name%
echo *******************************************************************************
  set StartExe=
  call .\_interactiveProcessStop.Bat %OCPENV_CONNECT_Hostname% %OCPENV_CONNECT_Username% %OCPENV_CONNECT_Password% %Executable% %OCPENV_DEPLOY_STOPPROCESS_TIMEOUT%
  if %OCP_ErrorLevel% equ 0 set StartProcess=True
  if %OCP_ErrorLevel% equ 1 echo %Name% is not started
  if %OCP_ErrorLevel% geq 2 (goto End) else set OCP_ErrorLevel=0
:SkipStop

rem cleanup all files
if defined OCPENV_DEPLOY_PcdAccessStd        call :StdCleanup
if %OCP_ErrorLevel% geq 1 goto Error
if defined OCPENV_DEPLOY_PcdAccessConfig     call :CfgCleanup
if %OCP_ErrorLevel% geq 1 goto Error

rem deploy all files
if defined OCPENV_DEPLOY_PcdAccessStd        call :StdDeploy
if %OCP_ErrorLevel% geq 1 goto Error
if defined OCPENV_DEPLOY_PcdAccessConfig     call :CfgDeploy
if %OCP_ErrorLevel% geq 1 goto Error

rem start executable
if not defined StartProcess goto SkipStart
echo *******************************************************************************
echo restart %Name%
echo *******************************************************************************
  call .\_interactiveProcessStart.Bat %OCPENV_CONNECT_Hostname% %OCPENV_CONNECT_Username% %OCPENV_CONNECT_Password% %Executable%
  if %OCP_ErrorLevel% geq 1 goto End
:SkipStart

goto End

rem ***********************************************************************
rem configuration files
rem ***********************************************************************
:CfgCleanup
set TargetFolder=\\%Hostname%\OpconApp$\PcdAccess

echo.
echo *******************************************************************************
echo cleaning up %Name% configuration files
echo *******************************************************************************

del /q "%TargetFolder%\*.Xml" 2>NUL

goto :EOF

:CfgDeploy
set TargetFolder=\\%Hostname%\OpconApp$\PcdAccess
set SourceFolder=%BaseDir%..\PcdAccess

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
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "%TargetFolder%" PcdAccessConfig.Xml %OCPENV_DEPLOY_ROBOCOPY%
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
set TargetFolder=\\%Hostname%\OpconApp$\PcdAccess

echo.
echo *******************************************************************************
echo cleaning up %Name% standard files
echo *******************************************************************************

rd /s /q "%TargetFolder%\OPCON_Legal"            2>NUL
del /q "%TargetFolder%\*.Dll"                    2>NUL
del /q "%TargetFolder%\*.Pdb"                    2>NUL
del /q "%TargetFolder%\*.Exe"                    2>NUL
del /q "%TargetFolder%\*.Config"                 2>NUL
del /q \\%Hostname%\OpconApp$\StartPcdAccess.Bat 2>NUL

goto :EOF

:StdDeploy
set TargetFolder=\\%Hostname%\OpconApp$\PcdAccess
set SourceFolder=%BaseDir%..\..\Std\PcdAccess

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
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "%TargetFolder%" *.Exe *.Dll *.Pdb *.Config /np %OCPENV_DEPLOY_ROBOCOPY%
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

rem install COM DLL
if defined OCPENV_DEPLOY_RAT_LEGACY (
  .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:20 /User:Privileged /Command:"cmd /c regsvr32 /s %TargetFolder%\OpConTelegram.dll"
) else (
  .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:20 /User:Privileged /Command:"cmd /c regsvr32 /s %TargetFolder%\OpConTelegram.dll" /Function:RunProcess /AppName:%OCPENV_DEPLOY_CERTAPPNAME%
)

rem copy start batch
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "\\%Hostname%\OpconApp$" StartPcdAccess.Bat %OCPENV_DEPLOY_ROBOCOPY%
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
