rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   DeployHmiStd.Bat                                     */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *    Date          :   29.07.2020                                           */
rem *    Version       :   V2.02                                                */
rem *    Author        :   car2fe, dea1fe, sph1fe                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - deploys HMI to target system                                         */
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
rem *    - V2.03  26.11.2021 - car2fe                                           */
rem *      replaced OES with CpStudio                                           */
rem *    - V2.02  29.07.2020 - sph1fe                                           */
rem *      deploy MQTT and 3DNavigation folder to targetsystem                  */
rem *      stop mosquitto at the start of deployment                            */
rem *    - V2.01  15.07.2020 - car2fe                                           */
rem *      removed registration of EcTopology.dll                               */
rem *    - V2.00  30.06.2020 - car2fe                                           */
rem *      switch to Nexeed environment                                         */
rem *        Opcon.RAT  -> Nexeed.RAT                                           */
rem *        HMI modulo -> HMI                                                  */
rem *    - V1.32  15.01.2019 - sph1fe                                           */
rem *      copy also DAT-File templates to HMI folder                           */
rem *    - V1.31  30.11.2017 - sph1fe                                           */
rem *      copy About folder to targetsystem                                    */
rem *    - V1.30  10.03.2017 - sph1fe                                           */
rem *      copy Apps and Addons folder to targetsystem                          */                                              
rem *    - V1.20  10.08.2016 - car2fe                                           */
rem *      parameters for robocopy from environment variable                    */
rem *      timeout for stopping process from environment variable               */
rem *      added debugging info                                                 */
rem *      errorlevel check robocopy from GEQ 9 -> GEQ 4                        */
rem *    - V1.10  08.06.2016 - car2fe                                           */
rem *      batch did not work with parentheses in path                          */
rem *      batch did not work if path environment variable is corrupted         */
rem *    - V1.01  04.12.2014 - dea1fe                                           */
rem *      added ATD files                                                      */
rem *    - V1.00  13.03.2014 - car2fe                                           */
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
rem OCPENV_DEPLOY_HmiStd=True/False
if defined OCPENV_DEPLOY_HmiStd (
  if /i "%OCPENV_DEPLOY_HmiStd%"=="True" (
    set StopProcess=True
  ) else (set OCPENV_DEPLOY_HmiStd=)
)

rem check if we have to deploy HMI configuration files
rem OCPENV_DEPLOY_HmiConfig=True/False
if defined OCPENV_DEPLOY_HmiConfig (
  if /i "%OCPENV_DEPLOY_HmiConfig%"=="True" (
    set StopProcess=True
  ) else (set OCPENV_DEPLOY_HmiConfig=)
)

rem for compatibility with CpStudio versions < 5.3:
rem if the env var for 3DNavigation does not exist, use the HmiConfig env var to decide whether the 3DNavigation is deployed
if not defined OCPENV_DEPLOY_Hmi3dNavigation (
  if defined OCPENV_DEPLOY_HmiConfig (
    set OCPENV_DEPLOY_Hmi3dNavigation=True
  )
)

rem check if we have to deploy the 3DNavigation folder
rem OCPENV_DEPLOY_Hmi3dNavigation=True/False
if defined OCPENV_DEPLOY_Hmi3dNavigation (
  if /i "%OCPENV_DEPLOY_Hmi3dNavigation%"=="True" (
    set StopProcess=True
  ) else (set OCPENV_DEPLOY_Hmi3dNavigation=)
)

rem check HMI version/set default version if not defined
if not defined OCPENV_DEPLOY_HmiVersion set OCPENV_DEPLOY_HmiVersion=V5_0

rem stop HMI
if not defined StopProcess goto SkipStop
echo.
echo *******************************************************************************
echo stop HMI
echo *******************************************************************************
  set StartHMI=
  set Executable=%OCPENV_TARGET_OPCON_APP_PATH%\HMI\Opcon.HMI.Modulo.Exe
  call .\_interactiveProcessStop.Bat %OCPENV_CONNECT_Hostname% %OCPENV_CONNECT_Username% %OCPENV_CONNECT_Password% %Executable% 10 ForceAfterTimeout
  if %OCP_ErrorLevel% equ 0 set StartProcess=True
  if %OCP_ErrorLevel% equ 1 echo HMI is not started
  if %OCP_ErrorLevel% geq 2 (goto End) else set OCP_ErrorLevel=0
echo *******************************************************************************
echo stop MQTT
echo *******************************************************************************
 set ExecutableMQTT=%OCPENV_TARGET_OPCON_APP_PATH%\HMI\MQTT\mosquitto.Exe
 call .\_interactiveProcessStop.Bat %OCPENV_CONNECT_Hostname% %OCPENV_CONNECT_Username% %OCPENV_CONNECT_Password% %ExecutableMQTT% %OCPENV_DEPLOY_STOPPROCESS_TIMEOUT%
 set OCP_ErrorLevel=0
echo *******************************************************************************
echo stop OPC UA pipe
echo *******************************************************************************
 set ExecutablePipeOpcUa=%OCPENV_TARGET_OPCON_APP_PATH%\HMI\3DNavigation\VirtualAssist\VirtualAssist_Data\StreamingAssets\Pipe\PipeOpcuaComm.exe
 call .\_interactiveProcessStop.Bat %OCPENV_CONNECT_Hostname% %OCPENV_CONNECT_Username% %OCPENV_CONNECT_Password% %ExecutablePipeOpcUa% %OCPENV_DEPLOY_STOPPROCESS_TIMEOUT%
 set OCP_ErrorLevel=0
:SkipStop

rem cleanup all files
if defined OCPENV_DEPLOY_HmiStd        call :StandardFilesCleanup
if %OCP_ErrorLevel% geq 1 goto Error
if defined OCPENV_DEPLOY_HmiConfig     call :ConfigurationFilesCleanup
if %OCP_ErrorLevel% geq 1 goto Error
 
rem deploy all files
if defined OCPENV_DEPLOY_HmiStd        call :StandardFilesDeploy
if %OCP_ErrorLevel% geq 1 goto Error
if defined OCPENV_DEPLOY_HmiConfig     call :ConfigurationFilesDeploy
if %OCP_ErrorLevel% geq 1 goto Error

rem update 3DNavigation files
if defined OCPENV_DEPLOY_Hmi3dNavigation call :3DNavigationUpdate
if %OCP_ErrorLevel% geq 1 goto Error

rem start HMI
if not defined StartProcess goto SkipStart
echo *******************************************************************************
echo restart HMI
echo *******************************************************************************
  call .\_interactiveProcessStart.Bat %OCPENV_CONNECT_Hostname% %OCPENV_CONNECT_Username% %OCPENV_CONNECT_Password% %Executable%
  if %OCP_ErrorLevel% geq 1 goto End
:SkipStart

goto End


rem ***********************************************************************
rem HMI configuration files
rem ***********************************************************************
:ConfigurationFilesCleanup

echo.
echo *******************************************************************************
echo cleaning up HMI configuration files
echo *******************************************************************************
set TargetFolder=\\%Hostname%\OpconApp$\HMI
del /q "%TargetFolder%\Config.Xml"                  2>NUL
del /q "%TargetFolder%\Opcon.HMI.Modulo.*.lng"      2>NUL
del /q "%TargetFolder%\Opcon.HMI.Modulo.Gui.Config" 2>NUL
del /q "%TargetFolder%\Opcon.HMI.Modulo.Vwn"        2>NUL
del /q "%TargetFolder%\*.dat"                       2>NUL
del /q "%TargetFolder%\PlcHandler*.ini"             2>NUL

goto :EOF

:ConfigurationFilesDeploy
echo.
echo *******************************************************************************
echo deploying HMI configuration files
echo *******************************************************************************
set TargetFolder=\\%Hostname%\OpconApp$\HMI
set SourceFolder=%BaseDir%..\Hmi

rem create HMI folder on target
if not exist %TargetFolder% md %TargetFolder%

rem check if source folder is present
if exist "%SourceFolder%" goto SkipError1
set Err=The source folder '%SourceFolder%' does not exist (CpStudio Export/Configuration missing?)
set OCP_ErrorLevel=1
goto :EOF
:SkipError1

rem copy configuration files
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "%TargetFolder%" Config.Xml OpCon.HMI.Modulo.*.lng OpCon.HMI.Modulo.Gui.Config OpCon.HMI.Modulo.Vwn *.dat PlcHandler*.ini %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

echo.
echo *******************************************************************************
echo deploying HMI smartforms
echo *******************************************************************************
set TargetFolder=\\%Hostname%\OpconApp$\HMI\Smartforms
set SourceFolder=%BaseDir%..\Hmi\Smartforms


rem create HMI\Smartforms folder on target
if not exist %TargetFolder% md %TargetFolder%

rem check if source folder is present  
if exist "%SourceFolder%" goto SkipError2
set Err=The source folder '%SourceFolder%' does not exist
set OCP_ErrorLevel=1
goto :EOF
:SkipError2

rem copy smartform files
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "%TargetFolder%" *.sfc *.resources /mir %OCPENV_DEPLOY_ROBOCOPY%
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
rem HMI standard files
rem ***********************************************************************
:StandardFilesCleanup
set TargetFolder=\\%Hostname%\OpconApp$\HMI

echo.
echo *******************************************************************************
echo cleaning up HMI standard files
echo *******************************************************************************

rd /s /q "%TargetFolder%\NexeedLegal"                 2>NUL
rd /s /q "%TargetFolder%\Apps"                        2>NUL
rd /s /q "%TargetFolder%\Addons"                      2>NUL
rd /s /q "%TargetFolder%\About"                       2>NUL
rd /s /q "%TargetFolder%\MQTT"                        2>NUL
rd /s /q "%TargetFolder%\runtimes"                    2>NUL
del /q "%TargetFolder%\*.Dll"                         2>NUL
del /q "%TargetFolder%\*.Exe"                         2>NUL
del /q "%TargetFolder%\*.Lic"                         2>NUL
del /q "%TargetFolder%\*.ocx"                         2>NUL
del /q "%TargetFolder%\OpCon.HMI.Modulo.exe.config"   2>NUL

rem remove start batch
del /q \\%Hostname%\OpconApp$\StartHmi.Bat

goto :EOF

:StandardFilesDeploy
set TargetFolder=\\%Hostname%\OpconApp$\HMI
set SourceFolder=%BaseDir%..\..\Std\Hmi_%OCPENV_DEPLOY_HmiVersion%

echo.
echo *******************************************************************************
echo deploying HMI standard files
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

rem copy standard files
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "%TargetFolder%" *.Exe *.Dll *.Lic *.ocx OpCon.HMI.Modulo.exe.config %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

set TargetAppFolder=\\%Hostname%\OpconApp$\HMI\Apps
set SourceAppFolder=%BaseDir%..\Hmi\Apps

rem check if source folder is present  
if not exist "%SourceAppFolder%" goto AfterApps

rem copy App files
set Command=%systemroot%\system32\robocopy "%SourceAppFolder%" "%TargetAppFolder%" /e %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

:AfterApps

set TargetAboutFolder=\\%Hostname%\OpconApp$\HMI\About
set SourceAboutFolder=%BaseDir%..\Hmi\About

rem check if source folder is present  
if not exist "%SourceAboutFolder%" goto AfterAboutInfo

rem copy App files
set Command=%systemroot%\system32\robocopy "%SourceAboutFolder%" "%TargetAboutFolder%" /e %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

:AfterAboutInfo

rem check if Addons folder is present  
if not exist "%SourceFolder%\Addons" goto :AfterAddons

rem copy Addons folder
set Command=%systemroot%\system32\robocopy "%SourceFolder%\Addons" "%TargetFolder%\Addons" *.* /e %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

:AfterAddons

rem check if MQTT folder is present  
if not exist "%SourceFolder%\MQTT" goto :AfterMQTT

rem copy MQTT folder
set Command=%systemroot%\system32\robocopy "%SourceFolder%\MQTT" "%TargetFolder%\MQTT" *.* /e %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

:AfterMQTT

rem check if NexeedLegal folder is present  
if not exist "%SourceFolder%\NexeedLegal" goto :AfterNexeedLegal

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

rem check if runtimes folder (containing a WebView2 dll) is present 
if not exist "%SourceFolder%\runtimes" goto :AfterRuntimes

rem copy runtimes folder
set Command=%systemroot%\system32\robocopy "%SourceFolder%\runtimes" "%TargetFolder%\runtimes" *.* /e %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

:AfterRuntimes

rem copy start batch
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "\\%Hostname%\OpconApp$" StartHmi.Bat %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)

echo.
echo *******************************************************************************
echo register OCX
echo *******************************************************************************
for %%i in ("%SourceFolder%\*.ocx") do (
  if defined OCPENV_DEPLOY_RAT_LEGACY (
    .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:20 /User:Privileged /Command:"cmd /c regsvr32 /s %OCPENV_TARGET_OPCON_APP_PATH%\HMI\%%~nxi"
  ) else (
    .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:20 /User:Privileged /Command:"cmd /c regsvr32 /s %OCPENV_TARGET_OPCON_APP_PATH%\HMI\%%~nxi" /Function:RunProcess /AppName:%OCPENV_DEPLOY_CERTAPPNAME%
  )
  if errorlevel 1 set OCP_ErrorLevel=%ERRORLEVEL%
)

rem for %%i in ("%SourceFolder%\EcTopology.Dll") do (
rem   if defined OCPENV_DEPLOY_RAT_LEGACY (
rem     .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:20 /User:Privileged /Command:"cmd /c regsvr32 /s %OCPENV_TARGET_OPCON_APP_PATH%\HMI\%%~nxi"
rem   ) else (
rem     .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:20 /User:Privileged /Command:"cmd /c regsvr32 /s %OCPENV_TARGET_OPCON_APP_PATH%\HMI\%%~nxi" /Function:RunProcess /AppName:%OCPENV_DEPLOY_CERTAPPNAME%
rem   )
rem   if errorlevel 1 set OCP_ErrorLevel=%ERRORLEVEL%
rem )

goto :EOF

rem ***********************************************************************
rem 3D Navigation files
rem ***********************************************************************
:3DNavigationUpdate

set TargetFolder=\\%Hostname%\OpconApp$\HMI\3DNavigation
set SourceFolder=%BaseDir%..\Hmi\3DNavigation

rem check if 3DNavigation folder is present in project. Otherwise delete it on the target.
if not exist "%SourceFolder%" (
  rd  /s /q   "%TargetFolder%"			     2>NUL
  goto :EOF
)

rem create HMI\3DNavigation folder on target
if not exist %TargetFolder% md %TargetFolder%

echo.
echo *******************************************************************************
echo deploying 3DNavigation files
echo *******************************************************************************
rem copy 3DNavigation folder
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "%TargetFolder%" *.* /mir %OCPENV_DEPLOY_ROBOCOPY%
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
