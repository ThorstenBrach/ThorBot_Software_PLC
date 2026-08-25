rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   GetDeployConfiguration.Bat                           */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *    Date          :   30.06.2020                                           */
rem *    Version       :   V2.00                                                */
rem *    Author        :   car2fe                                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - reads deploy configuration from configuration file                   */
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
rem *      batch did not work with parentheses in path                          */
rem *    - V1.00  13.03.2014 - car2fe                                           */
rem *      initial version                                                      */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
pushd %~dp0

rem file extension for host configuration file
set OCPTMPGDC_HostExtension=nxhc
set OCPTMPGDC_DeployExtension=nxdc

rem take over command line parameters
set OCPTMPGDC_AppPath=%~1
set OCPTMPGDC_Prefix=%2
set OCPTMPGDC_CfgFile=%~3

rem check if configuration file provided -> if not search for it
if "%OCPTMPGDC_CfgFile%" equ "" goto Search

rem configuration file provided -> check for valid extension
if /I "%~x3" equ ".%OCPTMPGDC_HostExtension%"    goto Valid
if /I "%~x3" equ ".%OCPTMPGDC_DeployExtension%"  goto Valid

set OCPTMPGDC_Err=parameter error - configuration file has invalid extension '%~x3'
set OCP_ErrorLevel=1
goto Error

:Valid
rem apply deploy extension (batch may be called by host or deploy configuration file)
set OCPTMPGDC_CfgFile=%~dpn3.%OCPTMPGDC_DeployExtension%

rem check if application path is defined
if not defined OCPTMPGDC_AppPath (
  set OCPTMPGDC_Err=parameter error - caller did not provide application path
  set OCP_ErrorLevel=1
  goto Error
)
rem check if prefix is defined
if not defined OCPTMPGDC_Prefix (
  set OCPTMPGDC_Err=parameter error - caller did not provide prefix
  set OCP_ErrorLevel=1
  goto Error
)

rem we have to search for deploy configuration file if caller doesn't provide it
:Search
if defined OCPTMPGDC_CfgFile goto SkipSearch
set OCPTMPGDC_Wildcard=*.%OCPTMPGDC_DeployExtension%
set OCPTMPGDC_SearchPattern=%OCPTMPGDC_AppPath%%OCPTMPGDC_Wildcard%

rem count files and save first found filename
setlocal EnableDelayedExpansion
set /a OCPTMPGDC_ConfigCount=0
for %%i in ("%OCPTMPGDC_SearchPattern%") do (
  set /a OCPTMPGDC_ConfigCount+=1
  if !OCPTMPGDC_ConfigCount! EQU 1 set OCPTMPGDC_CfgFile=%%i
)
if !OCPTMPGDC_ConfigCount! EQU 0 (
  set OCPTMPGDC_Err=no deploy configuration file found '%OCPTMPGDC_Wildcard%'
  set OCP_ErrorLevel=1
  goto Error
)
if !OCPTMPGDC_ConfigCount! GEQ 2 (
  set OCPTMPGDC_Err=multiple deploy configuration files found '%OCPTMPGDC_Wildcard%'
  set OCP_ErrorLevel=1
  goto Error
)
endlocal & set OCPTMPGDC_CfgFile=%OCPTMPGDC_CfgFile%
:SkipSearch

rem check if file exists
if exist "%OCPTMPGDC_CfgFile%" goto SkipError
set OCPTMPGDC_Err=deploy configuration file '%OCPTMPGDC_CfgFile%' does not exist
set OCP_ErrorLevel=1
goto Error
:SkipError

rem read configuration
call .\_readXmlEnvironment.Bat "%OCPTMPGDC_CfgFile%" %OCPTMPGDC_Prefix%
set OCP_ErrorLevel=%ERRORLEVEL%
if %OCP_ErrorLevel% GEQ 1 goto End

rem return base directory
for %%F in ("%OCPTMPGDC_CfgFile%") do set %OCPTMPGDC_Prefix%BaseDir=%%~dpF
rem return filename
for %%F in ("%OCPTMPGDC_CfgFile%") do set %OCPTMPGDC_Prefix%Filename=%%~nF

rem extract filename from configuration file for error output
for %%F in ("%OCPTMPGDC_CfgFile%") do set OCPTMPGDC_CfgFile=%%~nxF 

goto End

:Error
call .\ErrorOutput.Bat "%OCPTMPGDC_Err%" %OCP_ErrorLevel% "%0" 
goto End

:End
popd

rem cleanup environment variables
for /F "tokens=1 delims==" %%i in ('set OCPTMPGDC_') do set %%i=

rem transfer error level to caller
exit /B %OCP_ErrorLevel%
