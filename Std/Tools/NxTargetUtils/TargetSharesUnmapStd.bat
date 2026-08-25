rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *           Copyright (c) Robert Bosch GmbH PA-ATMO1/SGS3 2014-2016         */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   TargetSharesUnmapStd.Bat                             */
rem *    Project       :   OpCon plus standard batch                            */
rem *    Date          :   08.06.2016                                           */
rem *    Version       :   V1.10                                                */
rem *    Author        :   car2fe                                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - Unmaps local drives for OpconApp$ and OpconData$ share of target     */
rem *      system                                                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    parameters : %1 - hostname                                             */
rem *                                                                           */
rem *    errorlevel :  0   - command finished with succes                       */
rem *                  <>0 - command finished with error                        */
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
  set OCP_ErrorLevel=1
  goto Error
)

rem check if data drive exists
set DataDrive=
set DataShare=\\%Hostname%\OpConData$
for /f "tokens=2,3" %%i in ('%systemroot%\system32\net use') do (if /I "%%j" EQU "%DataShare%" set DataDrive=%%i)
if not defined DataDrive goto SkipDataDrive

rem unmap data drive
%systemroot%\system32\net use %DataDrive% /delete /yes >NUL
set OCP_ErrorLevel=%ERRORLEVEL%
if %OCP_ErrorLevel% GEQ 1 goto Error2

:SkipDataDrive

rem check if application drive exists
set AppDrive=
set AppShare=\\%Hostname%\OpConApp$
for /f "tokens=2,3" %%i in ('%systemroot%\system32\net use') do (if /I "%%j" EQU "%AppShare%" set AppDrive=%%i)
if not defined AppDrive goto SkipAppDrive

rem map application drive
%systemroot%\system32\net use %AppDrive% /delete /yes >NUL
set OCP_ErrorLevel=%ERRORLEVEL%
if %OCP_ErrorLevel% GEQ 1 goto Error2

:SkipAppDrive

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
