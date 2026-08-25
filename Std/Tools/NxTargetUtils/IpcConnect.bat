rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *           Copyright (c) Robert Bosch GmbH PA-ATMO1/SGS3 2014-2016         */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   TargetIpcConnectStd.Bat                              */
rem *    Project       :   OpCon plus standard batch                            */
rem *    Date          :   08.06.2016                                           */
rem *    Version       :   V1.10                                                */
rem *    Author        :   car2fe                                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - Connect to target system via IPC$                                    */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    parameters   %1 - hostname                                             */
rem *                 %2 - username                                             */
rem *                 %3 - password                                             */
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
set Username=%2
set Password=%3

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

rem disconnect IPC$ to clean up old connections
%systemroot%\system32\net use \\%Hostname%\IPC$ /delete /yes >NUL 2>NUL

rem connect IPC$
%systemroot%\system32\net use \\%Hostname%\IPC$ %Password% /user:%Username% /persistent:no
set OCP_ErrorLevel=%ERRORLEVEL%
if %OCP_ErrorLevel% GEQ 1 goto Error2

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
