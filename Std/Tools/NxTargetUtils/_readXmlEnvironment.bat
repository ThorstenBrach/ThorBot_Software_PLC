rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem * Copyright (c) Robert Bosch Manufacturing Solutions GmbH PA-ATMO1/SGS3 2014*/
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   _readXmlEnvironment                                  */
rem *    Project       :   OpCon plus standard batch                            */
rem *    Date          :   14.07.2017                                           */
rem *    Version       :   V1.01                                                */
rem *    Author        :   car2fe                                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - Installs an operating system service                                 */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    parameters   %1 - configuration file                                   */
rem *                 %2 - optional prefix for environment variable             */
rem *                                                                           */
rem *    errorlevel :  0 - success                                              */
rem *                  1 - argument count invalid                               */
rem *                  2 - xml file does not exist                              */
rem *                  3 - xml file is not well formed                          */
rem *                  4 - no entry found in xml file                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Moduleversions                                                         */
rem *    - V1.01  14.07.2017 - car2fe                                           */
rem *      corrected path for cscript                                           */
rem *    - V1.00  13.03.2014 - car2fe                                           */
rem *      initial version                                                      */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
pushd %~dp0

set OCPTMP_OutFile=%TEMP%\%~n1_%RANDOM%.txt

setlocal

rem cleanup previous environment variables
if not "%2"=="" (
  set %2>%OCPTMP_OutFile% 2>NUL
  for /F "tokens=1 delims==" %%i in (%OCPTMP_OutFile%) do set "%%i="
)

rem read environment variables
%systemroot%\system32\cscript //nologo .\_ReadXmlEnvironment.Vbs %1 %2 >%OCPTMP_OutFile%
set OCP_ErrorLevel=%ERRORLEVEL%
if %OCP_ErrorLevel% GEQ 1 goto Error

goto End

:Error
if %OCP_ErrorLevel% EQU 1 set Err=argument count invalid
if %OCP_ErrorLevel% EQU 2 set Err='%~nx1' does not exist
if %OCP_ErrorLevel% EQU 3 set Err='%~nx1' is not well formed
if %OCP_ErrorLevel% EQU 4 set Err=no entry found in '%~nx1'

call .\ErrorOutput.Bat "%Err%" %OCP_ErrorLevel% "%0" 
goto End

:End
popd
endlocal & set OCP_ErrorLevel=%OCP_ErrorLevel%

rem set environment variables
if %OCP_ErrorLevel% equ 0 (
  for /F "tokens=1" %%i in (%OCPTMP_OutFile%) do set %%i
)

del /q %OCPTMP_OutFile% >NUL
set OCPTMP_OutFile=

rem transfer error level to caller
exit /B %OCP_ErrorLevel%
