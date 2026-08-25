rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   DeployLicenseServerStd.Bat                           */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *    Date          :   17.07.2020                                           */
rem *    Version       :   V2.10                                                */
rem *    Author        :   car2fe                                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - deploys Nexeed License Server to target system                       */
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
rem *    - V2.10  01.10.2020 - car2fe                                           */
rem *      added legal documents                                                */
rem *    - V2.00  17.07.2020 - car2fe                                           */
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

rem check if we have to deploy LicenseServer standard files
rem OCPENV_DEPLOY_PartCounterStd=True/False
if defined OCPENV_DEPLOY_LicServerStd (
  if /i "%OCPENV_DEPLOY_LicServerStd%"=="True" (
    set Uninstall=True
  ) else (set OCPENV_DEPLOY_LicServerStd=)
)

rem no configuration files yet
set OCPENV_DEPLOY_LicServerConfig=

rem common used vars
set Name=License Server
set ServiceName=Bosch.Nexeed.Automation.LocalLicense.Server
set ServiceExe=%ServiceName%%OCPENV_TARGET_OPCON_CONTROL_OS_BITS%.exe
set ServiceExeTarget=%OCPENV_TARGET_OPCON_APP_PATH%\LLS\%ServiceExe%
rem echo %Name%
rem echo %ServiceName%
rem echo %ServiceExe%
rem echo %ServiceExeTarget%

rem uninstall license server
if not defined Uninstall goto SkipUninstall

echo *******************************************************************************
echo check if %ServiceName% is installed
echo *******************************************************************************
rem check if the service is installed
if defined OCPENV_DEPLOY_RAT_LEGACY (
  .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:120 /User:Privileged /Command:"cmd /c sc query %ServiceName%"
) else (
  .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:120 /User:Privileged /Command:"cmd /c sc query %ServiceName%" /Function:RunProcess /AppName:%OCPENV_DEPLOY_CERTAPPNAME%
)
rem check for RAT or other error
set OCP_ErrorLevel=%errorlevel%
if %OCP_ErrorLevel% GEQ 20000 goto Error2
if %errorlevel% equ 0 (echo %ServiceName% is installed) else (echo %ServiceName% is not installed)
if %errorlevel% neq 0 goto SkipUninstall

echo *******************************************************************************
echo deactivate %ServiceName%
echo *******************************************************************************
rem sets the service start type to demand and stops the service
call .\_serviceDeactivate.Bat %OCPENV_CONNECT_Hostname% %OCPENV_CONNECT_Username% %OCPENV_CONNECT_Password% "%ServiceName%"
if %OCP_ErrorLevel% geq 1 goto End

echo *******************************************************************************
echo unregister eventlog %ServiceName%
echo *******************************************************************************
if defined OCPENV_DEPLOY_RAT_LEGACY (
  .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:120 /User:Privileged /Command:"cmd /c %ServiceExeTarget% -unregistersyslog"
) else (
  .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:120 /User:Privileged /Command:"cmd /c %ServiceExeTarget% -unregistersyslog" /Function:RunProcess /AppName:%OCPENV_DEPLOY_CERTAPPNAME%
)
set OCP_ErrorLevel=%errorlevel%
if %OCP_ErrorLevel% GEQ 20000 goto Error2
if %OCP_ErrorLevel% geq 1 goto Error

echo *******************************************************************************
echo unregister service %ServiceName%
echo *******************************************************************************
if defined OCPENV_DEPLOY_RAT_LEGACY (
  .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:120 /User:Privileged /Command:"cmd /c %ServiceExeTarget% -unregisterservice"
) else (
  .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:120 /User:Privileged /Command:"cmd /c %ServiceExeTarget% -unregisterservice" /Function:RunProcess /AppName:%OCPENV_DEPLOY_CERTAPPNAME%
)
set OCP_ErrorLevel=%errorlevel%
if %OCP_ErrorLevel% GEQ 20000 goto Error2
if %OCP_ErrorLevel% geq 1 goto Error

:SkipUninstall
set OCP_ErrorLevel=0

rem cleanup all files
if defined OCPENV_DEPLOY_LicServerStd          call :StdCleanup
if %OCP_ErrorLevel% geq 1 goto Error
rem if defined OCPENV_DEPLOY_LicServerConfig       call :CfgCleanup
rem if %OCP_ErrorLevel% geq 1 goto Error

rem deploy all files
if defined OCPENV_DEPLOY_LicServerStd          call :StdDeploy
if %OCP_ErrorLevel% geq 1 goto Error
rem if defined OCPENV_DEPLOY_LicServerConfig       call :CfgDeploy
rem if %OCP_ErrorLevel% geq 1 goto Error

rem install the server
if not defined Uninstall goto SkipInstall

echo *******************************************************************************
echo register eventlog %ServiceName%
echo *******************************************************************************
if defined OCPENV_DEPLOY_RAT_LEGACY (
  .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:120 /User:Privileged /Command:"cmd /c %ServiceExeTarget% -registersyslog"
) else (
  .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:120 /User:Privileged /Command:"cmd /c %ServiceExeTarget% -registersyslog" /Function:RunProcess /AppName:%OCPENV_DEPLOY_CERTAPPNAME%
)
set OCP_ErrorLevel=%errorlevel%
if %OCP_ErrorLevel% GEQ 20000 goto Error2
if %OCP_ErrorLevel% geq 1 goto Error

echo *******************************************************************************
echo register service %ServiceName%
echo *******************************************************************************
if defined OCPENV_DEPLOY_RAT_LEGACY (
  .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:120 /User:Privileged /Command:"cmd /c %ServiceExeTarget% -registerservice"
) else (
  .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:120 /User:Privileged /Command:"cmd /c %ServiceExeTarget% -registerservice" /Function:RunProcess /AppName:%OCPENV_DEPLOY_CERTAPPNAME%
)
set OCP_ErrorLevel=%errorlevel%
if %OCP_ErrorLevel% GEQ 20000 goto Error2
if %OCP_ErrorLevel% geq 1 goto Error

echo *******************************************************************************
echo start service %ServiceName%
echo *******************************************************************************
if defined OCPENV_DEPLOY_RAT_LEGACY (
  .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:120 /User:Privileged /Command:"cmd /c net start %ServiceName%"
) else (
  .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:120 /User:Privileged /Command:"cmd /c net start %ServiceName%" /Function:RunProcess /AppName:%OCPENV_DEPLOY_CERTAPPNAME%
)
set OCP_ErrorLevel=%errorlevel%
if %OCP_ErrorLevel% GEQ 20000 goto Error2
if %OCP_ErrorLevel% geq 1 goto End

:SkipInstall

goto End

rem ***********************************************************************
rem cleanup configuration files
rem ***********************************************************************
:CfgCleanup

rem nothing to do

goto :EOF

:CfgDeploy
rem nothing to do

goto :EOF

rem ***********************************************************************
rem standard files
rem ***********************************************************************
:StdCleanup
set TargetFolder=\\%Hostname%\OpconApp$\LLS

echo.
echo *******************************************************************************
echo cleaning up %Name% standard files
echo *******************************************************************************

rd /s /q "%TargetFolder%\NEXEED_Legal" 2>NUL
del /q "%TargetFolder%\*.Exe"         2>NUL
del /q "%TargetFolder%\*.XML"         2>NUL
goto :EOF

:StdDeploy
set TargetFolder=\\%Hostname%\OpconApp$\LLS
set SourceFolder=%BaseDir%..\..\Std\LicServer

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
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "%TargetFolder%" *.Exe *.XML %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

rem check if NEXEED_Legal folder is present  
if not exist "%SourceFolder%\NEXEED_Legal" goto :Skip_NEXEED_Legal

rem copy OPCON_Legal folder
set Command=%systemroot%\system32\robocopy "%SourceFolder%\NEXEED_Legal" "%TargetFolder%\NEXEED_Legal" *.* %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

:Skip_NEXEED_Legal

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
