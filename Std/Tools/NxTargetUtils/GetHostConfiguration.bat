rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   GetHostConfiguration.Bat                             */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *    Date          :   30.06.2020                                           */
rem *    Version       :   V2.00                                                */
rem *    Author        :   car2fe                                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - reads host configuration from configuration file                     */
rem *      parameters %1 - application path (for searching configuration file)  */
rem *                 %2 - prefix for environment                               */
rem *                 %3 - optional : configuration file (host or deploy)       */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Moduleversions                                                         */
rem *    - V2.00  30.06.2020 - car2fe                                           */
rem *      switch to Nexeed (opdc -> nxdc, ophc -> nxhc)                        */
rem *    - V1.10  08.06.2016 - car2fe                                           */
rem *      batch did not work if path environment variable is corrupted         */
rem *    - V1.00  13.03.2014 - car2fe                                           */
rem *      initial version                                                      */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
pushd %~dp0

rem file extension for host configuration file
set OCPTMPGHC_HostExtension=nxhc
set OCPTMPGHC_DeployExtension=nxdc

rem take over command line parameters
set OCPTMPGHC_AppPath=%~1
set OCPTMPGHC_Prefix=%2
set OCPTMPGHC_CfgFile=%~3

rem check if configuration file provided -> if not search for it
if "%OCPTMPGHC_CfgFile%" equ "" goto Search

rem configuration file provided -> check for valid extension
if /i "%~x3" equ ".%OCPTMPGHC_HostExtension%"    goto Valid
if /i "%~x3" equ ".%OCPTMPGHC_DeployExtension%"  goto Valid

set OCPTMPGHC_Err=parameter error - configuration file has invalid extension '%~x3'
set OCP_ErrorLevel=1
goto Error

:Valid
set OCPTMPGHC_CfgFile=%~dpn3.%OCPTMPGHC_HostExtension%

rem check if application path is defined
if not defined OCPTMPGHC_AppPath (
  set OCPTMPGHC_Err=parameter error - caller did not provide application path
  set OCP_ErrorLevel=1
  goto Error
)
rem check if prefix is defined
if not defined OCPTMPGHC_Prefix (
  set OCPTMPGHC_Err=parameter error - caller did not provide prefix
  set OCP_ErrorLevel=1
  goto Error
)

rem we have to search for host configuration file if caller doesn't provide it
:Search
if defined OCPTMPGHC_CfgFile goto SkipSearch
set OCPTMPGHC_Wildcard=*.%OCPTMPGHC_HostExtension%
set OCPTMPGHC_SearchPattern=%OCPTMPGHC_AppPath%%OCPTMPGHC_Wildcard%

rem count files and save first found filename
setlocal EnableDelayedExpansion
set /a OCPTMPGHC_ConfigCount=0
for %%i in ("%OCPTMPGHC_SearchPattern%") do (
  set /a OCPTMPGHC_ConfigCount+=1
  if !OCPTMPGHC_ConfigCount! EQU 1 set OCPTMPGHC_CfgFile=%%i
)
if !OCPTMPGHC_ConfigCount! EQU 0 (
  set OCPTMPGHC_Err=no host configuration file found '%OCPTMPGHC_Wildcard%'
  set OCP_ErrorLevel=1
  goto Error
)
if !OCPTMPGHC_ConfigCount! GEQ 2 (
  set OCPTMPGHC_Err=multiple host configuration files found '%OCPTMPGHC_Wildcard%'
  set OCP_ErrorLevel=1
  goto Error
)
endlocal & set OCPTMPGHC_CfgFile=%OCPTMPGHC_CfgFile%
:SkipSearch

rem check if file exists
if exist "%OCPTMPGHC_CfgFile%" goto SkipError
set OCPTMPGHC_Err=host configuration file '%OCPTMPGHC_CfgFile%' does not exist
set OCP_ErrorLevel=1
goto Error
:SkipError

rem read configuration
call .\_readXmlEnvironment.Bat "%OCPTMPGHC_CfgFile%" %OCPTMPGHC_Prefix%
set OCP_ErrorLevel=%ERRORLEVEL%
if %OCP_ErrorLevel% GEQ 1 goto End

rem return base directory
for %%F in ("%OCPTMPGHC_CfgFile%") do set %OCPTMPGHC_Prefix%BaseDir=%%~dpF
rem return filename
for %%F in ("%OCPTMPGHC_CfgFile%") do set %OCPTMPGHC_Prefix%Filename=%%~nF

rem extract filename from configuration file for error output
for %%F in ("%OCPTMPGHC_CfgFile%") do set OCPTMPGHC_CfgFile=%%~nxF

rem check if all necessary variables are defined
if not defined %OCPTMPGHC_Prefix%Hostname (
  set OCPTMPGHC_Err=hostname is not defined in '%OCPTMPGHC_CfgFile%'
  set OCP_ErrorLevel=1
  goto Error
)
if not defined %OCPTMPGHC_Prefix%Username (
  set OCPTMPGHC_Err=username is not defined in '%OCPTMPGHC_CfgFile%'
  set OCP_ErrorLevel=1
  goto Error
)
if not defined %OCPTMPGHC_Prefix%Password (
  set OCPTMPGHC_Err=password is not defined in '%OCPTMPGHC_CfgFile%'
  set OCP_ErrorLevel=1
  goto Error
)

rem insert domain if not already defined in username
for /f "tokens=1,2 delims==" %%i in ('set %OCPTMPGHC_Prefix%') do (
  rem echo "%%i" "%%j"
  if /i "%%i"=="%OCPTMPGHC_Prefix%Hostname" set OCPTMPGHC_Host=%%j
  if /i "%%i"=="%OCPTMPGHC_Prefix%Username" set OCPTMPGHC_User=%%j
)
echo %OCPTMPGHC_User% | %systemroot%\system32\findstr /C:"\\" 1>nul
if errorlevel 1 (
  rem no domain in user name -> insert hostname as domain
  set %OCPTMPGHC_Prefix%Username=%OCPTMPGHC_Host%\%OCPTMPGHC_User%
)
goto End

:Error
call .\ErrorOutput.Bat "%OCPTMPGHC_Err%" %OCP_ErrorLevel% "%0" 
goto End

:End
popd

rem cleanup environment variables
for /F "tokens=1 delims==" %%i in ('set OCPTMPGHC_') do set %%i=

rem transfer error level to caller
exit /B %OCP_ErrorLevel%
