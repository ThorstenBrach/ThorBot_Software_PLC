rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *    All rights reserved.                                                   */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   CollectSupportDataStd.Bat                            */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - Collects support data from Nexeed Automation Control plus target     */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    parameters   %1 - hostname                                             */
rem *                 %2 - output                                               */
rem *                 %3 - timeout in s                                         */
rem *                                                                           */
rem *    errorlevel :  0   - command finished with success                      */
rem *                  <>0 - command finished with error                        */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Moduleversions                                                         */
rem *    - V1.00  01.12.2023 - car2fe                                           */
rem *      initial version                                                      */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
pushd %~dp0
setlocal

rem take over command line parameters
set Hostname=%1
set OutputDir=%~2
set Timeout=%3

rem check if hostname is defined
if not defined Hostname (
  set Err=parameter error - caller did not provide hostname
  set OCP_ErrorLevel=10
  goto Error
)
rem check if output directory is defined
if not defined OutputDir (
  set Err=parameter error - caller did not provide base directory
  set OCP_ErrorLevel=10
  goto Error
)
rem check if timeout is defined
if not defined Timeout (
  set Err=parameter error - caller did not provide the timeout
  set OCP_ErrorLevel=10
  goto Error
)

rem application name for certificate
set OCPENV_COLLECT_CERTAPPNAME="ControlPlusStudio(RAT)"

rem prepare output directory
if not exist "%OutputDir%" md "%OutputDir%"

rem Collect support data
call :CollectSupportData
if %OCP_ErrorLevel% geq 1 goto Error

rem upload all support data archives from target to development system
call :UploadSupportArchives
if %OCP_ErrorLevel% geq 1 goto Error

goto End

rem ***********************************************************************
rem Collect support data
rem ***********************************************************************
:CollectSupportData
echo.
echo *******************************************************************************
echo Collecting support data on %Hostname%
echo *******************************************************************************
if defined OCPENV_DEPLOY_RAT_LEGACY (
  .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:%Timeout% /User:Active /Hide /Command:"cmd /c %%OPCON_APP_PATH%%\CollectSupportData.bat %Timeout% CalledByRat" >NUL
) else (
  .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:%Timeout% /User:Active /Hide /Command:"cmd /c %%OPCON_APP_PATH%%\CollectSupportData.bat %Timeout% CalledByRat" /Function:RunProcess /AppName:%OCPENV_COLLECT_CERTAPPNAME% >NUL
)
set OCP_ErrorLevel=%ERRORLEVEL%

if %OCP_ErrorLevel% EQU 20001 (set err=Script on the target system reports PATH_MISSING   )
if %OCP_ErrorLevel% EQU 20002 (set err=Script on the target system reports DIRECTORY_ERROR)
if %OCP_ErrorLevel% GEQ 20004 (set err=Script on the target system reports unknown error  )
if %OCP_ErrorLevel% EQU 1     (set err=The required scripts are missing on the target system. Please deploy the 'OpconAppFiles' to your target system.)
goto :EOF

rem ***********************************************************************
rem Upload all support archives
rem ***********************************************************************
:UploadSupportArchives
set SourceFolder=\\%Hostname%\OpconData$
set TargetFolder=%OutputDir%

echo.
echo *******************************************************************************
echo Upload support data archives
echo *******************************************************************************

set Command=%systemroot%\system32\robocopy "%SourceFolder%" "%TargetFolder%" *_systemreport.zip %OCPENV_DEPLOY_ROBOCOPY% /mov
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
