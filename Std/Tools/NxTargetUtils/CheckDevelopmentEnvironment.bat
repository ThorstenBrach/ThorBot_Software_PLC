rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *     Copyright (c) 2014-2024 Robert Bosch Manufacturing Solutions GmbH     */
rem *     All rights reserved.                                                  */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   CheckDevelopmentEnvironment.Bat                      */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - Checks development system environment                                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    parameters : none                                                      */
rem *                                                                           */
rem *    errorlevel :  0   - development environment is OK                      */
rem *                  <>0 - development environment is not OK                  */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Moduleversions                                                         */
rem *    - V2.20  17.12.2024 - car2fe                                           */
rem *      - changed powershell execution policy to bypass                      */
rem *    - V2.10  30.09.2020 - car2fe                                           */
rem *      - added extended powershell check (call .ps1 file)                   */
rem *    - V2.00  20.07.2020 - car2fe                                           */
rem *      check powershell                                                     */
rem *    - V1.10  08.06.2016 - car2fe                                           */
rem *      added checks for OS executables                                      */
rem *    - V1.00  13.03.2014 - car2fe                                           */
rem *      initial version                                                      */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
pushd %~dp0
setlocal

rem ************************************
rem Check RAT Executable
rem ************************************
if defined OCPENV_DEPLOY_RAT_LEGACY (
  set Executable=.\OpCon.RAT\OpCon.RAT.Exec.exe
) else (
  set Executable=.\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe
)
if not exist "%Executable%" goto OpconNotFound

rem ************************************
rem check OS executables
rem ************************************
set Executable=cscript.exe
where %Executable% >NUL
if errorlevel 1 goto OsNotFound

set Executable=findstr.exe
where %Executable% >NUL
if errorlevel 1 goto OsNotFound

set Executable=net.exe
where %Executable% >NUL
if errorlevel 1 goto OsNotFound

set Executable=robocopy.exe
where %Executable% >NUL
if errorlevel 1 goto OsNotFound

rem Check if powershell is installed
set Executable=powershell
where %Executable% >NUL
if errorlevel 1 goto PsNotFound

rem Check if powershell itself is callable
powershell -ExecutionPolicy ByPass -NoProfile -Command "& {$a=600; $b=60; $c=6; exit ($a + $b + $c);}"
if %errorlevel% neq 666 goto PsNotCallable 

rem Check if powershell is able to call powershell script
powershell -ExecutionPolicy ByPass -NoProfile -File "%~dp0CheckPowershell.ps1"
if %errorlevel% neq 666 goto PsNotCallableScript 

endlocal
popd

exit /B 0

:PsNotFound
set OCP_ErrorLevel=1

echo.
echo Cannot find the powershell executable.
echo.
echo We need powershell to execute various commands on the target system.
echo Please install powershell.
echo.
pause
exit /B %OCP_ErrorLevel%

:PsNotCallable
set OCP_ErrorLevel=1

echo.
echo Cannot call powershell.
echo.
echo We need powershell to execute various commands on the target system.
echo Powershell installation seems to have a problem.
echo.
pause
exit /B %OCP_ErrorLevel%

:PsNotCallableScript
set OCP_ErrorLevel=1

echo.
echo Cannot call powershell script.
echo.
echo We need powershell to execute various commands on the target system.
echo Powershell seems to have a problem when calling scripts (error code : %errorlevel%).
echo.
pause
exit /B %OCP_ErrorLevel%

:OsNotFound
set OCP_ErrorLevel=1

echo.
echo Cannot find the operating system executable
echo.
echo %Executable%
echo.
echo We need the executable to execute various commands on the target system.
echo Please install the executable in the given path.
echo.
pause
exit /B %OCP_ErrorLevel%

:OpconNotFound
set OCP_ErrorLevel=1

echo.
echo Cannot find the Nexeed executable
echo.
echo %Executable%
echo.
echo We need the executable to execute various commands on the target system.
echo Please install the executable in the given path.
echo.
pause
exit /B %OCP_ErrorLevel%
