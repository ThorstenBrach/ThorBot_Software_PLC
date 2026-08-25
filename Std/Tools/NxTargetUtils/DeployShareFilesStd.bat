rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *     Copyright (c) 2014-2023 Robert Bosch Manufacturing Solutions GmbH     */
rem *     All rights reserved.                                                  */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   DeployShareFilesStd.Bat                              */
rem *    Project       :   OpCon plus standard batch                            */
rem *    Date          :   26.07.2023                                           */
rem *    Version       :   V1.40                                                */
rem *    Author        :   car2fe                                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - deploys files for target shares (OpconApp$ and OpconData$)           */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    parameters   %1 - base directory (station root)                        */
rem *                 %2 - hostname                                             */
rem *                 %3 - filename of configuration file is source directory   */
rem *                                                                           */
rem *    errorlevel :  0 - command finished with success                        */
rem *                 10 - caller did not provide argument                      */
rem *           other<>0 - command finished with error                          */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Moduleversions                                                         */
rem *    - V1.50  26.07.2023 - car2fe                                           */
rem *      added deployment for target specific startup files                   */
rem *    - V1.40  04.02.2019 - ukm2fe                                           */
rem *      added deployment for PublicConfig folder                             */
rem *    - V1.30  17.07.2017 - car2fe                                           */
rem *      deploy opcon data files did not copy subdirectories (/e was missing) */
rem *    - V1.20  10.08.2016 - car2fe                                           */
rem *      parameters for robocopy from environment variable                    */
rem *      added debugging info                                                 */
rem *      errorlevel check robocopy from GEQ 9 -> GEQ 4                        */
rem *    - V1.10  08.06.2016 - car2fe                                           */
rem *      batch did not work with parentheses in path                          */
rem *      batch did not work if path environment variable is corrupted         */
rem *    - V1.00  13.03.2014 - car2fe                                           */
rem *      initial version                                                      */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
pushd %~dp0
setlocal

rem take over command line parameters
set BaseDir=%~1
set Hostname=%2
set SrcDirName=%~3

rem check if base directory is defined
if not defined BaseDir (
  set Err=parameter error - caller did not provide base directory
  set OCP_ErrorLevel=1
  goto Error
)
rem check if hostname is defined
if not defined Hostname (
  set Err=parameter error - caller did not provide hostname
  set OCP_ErrorLevel=1
  goto Error
)
rem check if source directory name is defined
if not defined SrcDirName (
  set Err=parameter error - caller did not provide source directory name
  set OCP_ErrorLevel=1
  goto Error
)

rem check if we have to deploy the application files
rem OCPENV_DEPLOY_OpconAppFiles=True/False
if defined OCPENV_DEPLOY_OpconAppFiles (
  if /i "%OCPENV_DEPLOY_OpconAppFiles%"=="True" (
    set Dummy=True
  ) else (set OCPENV_DEPLOY_OpconAppFiles=)
)

rem check if we have to deploy the data files
rem OCPENV_DEPLOY_OpconDataFiles=True/False
if defined OCPENV_DEPLOY_OpconDataFiles (
  if /i "%OCPENV_DEPLOY_OpconDataFiles%"=="True" (
    set Dummy=True
  ) else (set OCPENV_DEPLOY_OpconDataFiles=)
)

rem check if we have to deploy the PublicConfig folder
rem OCPENV_DEPLOY_PublicConfig=True/False
if defined OCPENV_DEPLOY_PublicConfig (
  if /i "%OCPENV_DEPLOY_PublicConfig%"=="True" (
    set Dummy=True
  ) else (set OCPENV_DEPLOY_PublicConfig=)
)

rem cleanup all files
if defined OCPENV_DEPLOY_OpconAppFiles       call :OpconAppFilesCleanup
if %OCP_ErrorLevel% geq 1 goto Error
if defined OCPENV_DEPLOY_OpconDataFiles      call :OpconDataFilesCleanup
if %OCP_ErrorLevel% geq 1 goto Error

rem deploy all files
if defined OCPENV_DEPLOY_OpconAppFiles       call :OpconAppFilesDeploy
if %OCP_ErrorLevel% geq 1 goto Error
if defined OCPENV_DEPLOY_OpconDataFiles      call :OpconDataFilesDeploy
if %OCP_ErrorLevel% geq 1 goto Error
if defined OCPENV_DEPLOY_PublicConfig        call :PublicConfigDeploy
if %OCP_ErrorLevel% geq 1 goto Error

goto End

rem ***********************************************************************
rem Opcon application files
rem ***********************************************************************
:OpconAppFilesCleanup
rem cleanup is not possible, we don't know what we may clean up
goto :EOF

:OpconAppFilesDeploy
set TargetFolder=\\%Hostname%\OpconApp$
set SourceFolder=%BaseDir%%SrcDirName%\OPCON_APP_PATH

rem check if source folder is present (no error if not)
if not exist "%SourceFolder%" goto :EOF

echo.
echo *******************************************************************************
echo deploying Opcon application files
echo *******************************************************************************

rem copy the files
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "%TargetFolder%" *.* /XD SysDepStartup /e %OCPENV_DEPLOY_ROBOCOPY%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo %Command% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
%Command%
if errorlevel 4 set OCP_ErrorLevel=%ERRORLEVEL%
if %OCPENV_DEPLOY_DEBUG% EQU 1 echo ERRORLEVEL %errorlevel% >>"%OCPENV_DEPLOY_DEBUG_LOGBATCH%"
if %OCP_ErrorLevel% geq 1  (
  set Err=The command '%Command%' failed
  goto :EOF
)
rem replace the standard startup file with a specific file if it exists
if not defined OCPENV_DEPLOY_PlcType goto SkipSysDepFiles
set SYSDEPFILE=%SourceFolder%\SysDepStartup\%OCPENV_DEPLOY_PlcType%
if /i "%OCPENV_DEPLOY_IsPlc%" == "False" (
  set SYSDEPFILE=%SYSDEPFILE%\NexeedSystemStartup_HMI.bat
)
if /i "%OCPENV_DEPLOY_IsPlc%" == "True" (
  set SYSDEPFILE=%SYSDEPFILE%\NexeedSystemStartup_PLC.bat
)
set Command=copy /Y "%SYSDEPFILE%" "%TargetFolder%"
if exist "%SYSDEPFILE%" (
  %Command%  >NUL
  if errorlevel 1 set OCP_ErrorLevel=%ERRORLEVEL%
  if %OCP_ErrorLevel% geq 1  (
    set Err=The command '%Command%' failed
    goto :EOF 
  )
)
:SkipSysDepFiles
goto :EOF

rem ***********************************************************************
rem Opcon data files
rem ***********************************************************************
:OpconDataFilesCleanup
rem cleanup is not possible, we don't know what we may clean up
goto :EOF

:OpconDataFilesDeploy
set TargetFolder=\\%Hostname%\OpconData$
set SourceFolder=%BaseDir%%SrcDirName%\OPCON_DATA_PATH

rem check if source folder is present (no error if not)
if not exist "%SourceFolder%" goto :EOF

echo.
echo *******************************************************************************
echo deploying Opcon data files
echo *******************************************************************************

rem copy the files
set Command=%systemroot%\system32\robocopy "%SourceFolder%" "%TargetFolder%" *.* /e %OCPENV_DEPLOY_ROBOCOPY%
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
rem PublicConfig directory
rem ***********************************************************************

:PublicConfigDeploy
set TargetFolder=\\%Hostname%\OpconData$\PublicConfig
set SourceFolder=%BaseDir%..\PublicConfig

rem check if source folder is present (no error if not)
if not exist "%SourceFolder%" goto :EOF

echo.
echo *******************************************************************************
echo deploying PublicConfig folder
echo *******************************************************************************

rem copy the files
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
