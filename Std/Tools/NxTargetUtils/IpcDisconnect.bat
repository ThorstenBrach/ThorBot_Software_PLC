rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *           Copyright (c) Robert Bosch GmbH PA-ATMO1/SGS3 2014-2016         */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   IpcDisconnect.Bat                                    */
rem *    Project       :   OpCon plus standard batch                            */
rem *    Date          :   08.06.2016                                           */
rem *    Version       :   V1.10                                                */
rem *    Author        :   car2fe                                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - Disconnect from target system via IPC$                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    parameters   %1 - hostname                                             */
rem *                                                                           */
rem *    errorlevel :  0 - command finished with success                        */
rem *                 10 - caller did not provide argument                      */
rem *           other<>0 - command finished with error                          */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Moduleversions                                                         */
rem *    - V1.10  08.06.2016 - car2fe                                           */
rem *      batch did not work if path environment variable is corrupted         */
rem *    - V1.00  13.03.2014 - car2fe                                           */
rem *      initial version                                                      */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
pushd %~dp0
setlocal

rem take over command line parameters
set Hostname=%1

rem check if hostname is defined
if not defined Hostname (
  set Err=parameter error - caller did not provide hostname
  set OCP_ErrorLevel=10
  goto Error
)
rem check if connection exists
set Exists=
set Connection=\\%Hostname%\IPC$
for /f "tokens=2,3" %%i in ('%systemroot%\system32\net use') do (if /i "%%i" EQU "%Connection%" set Exists=True)
if not defined Exists goto SkipCleanup

rem disconnect
%systemroot%\system32\net use %Connection% /delete /yes >NUL
set OCP_ErrorLevel=%ERRORLEVEL%
if %OCP_ErrorLevel% GEQ 1 goto Error2
:SkipCleanup

goto End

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
