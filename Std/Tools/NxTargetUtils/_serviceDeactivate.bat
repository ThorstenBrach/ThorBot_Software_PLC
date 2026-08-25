rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   _serviceDeactivate.Bat                               */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *    Date          :   30.06.2020                                           */
rem *    Version       :   V2.00                                                */
rem *    Author        :   car2fe                                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - Deactivates an operating system service                              */
rem *      The service start type is set to disabled and the service is stopped */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    parameters   %1 - hostname                                             */
rem *                 %2 - username                                             */
rem *                 %3 - password                                             */
rem *                 %4 - service name                                         */
rem *                                                                           */
rem *    errorlevel :  0 - service installed                                    */
rem *                  1 - invalid parameter (batch does not exist on target)   */
rem *                  2 - service is not installed                             */
rem *                  9 - write filter is active, service cannot be deactivated*/
rem *                 10 - caller did not provide argument                      */
rem *              other - OS error                                             */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Moduleversions                                                         */
rem *    - V2.00  30.06.2020 - car2fe                                           */
rem *      switch to Nexeed environment                                         */
rem *        Opcon.RAT -> Nexeed.RAT                                            */
rem *    - V1.10  30.03.2014 - car2fe                                           */
rem *      added error message for enabled write filter                         */
rem *    - V1.00  04.12.2014 - car2fe                                           */
rem *      initial version                                                      */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
pushd %~dp0
setlocal

rem take over command line parameters
set Hostname=%1
set Username=%2
set Password=%3
set Service=%4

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
rem check if service is defined
if not defined Service (
  set Err=parameter error - caller did not provide service
  set OCP_ErrorLevel=10
  goto Error
)

rem run remote command
if defined OCPENV_DEPLOY_RAT_LEGACY (
  .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:120 /User:Privileged /Command:"cmd /c %%OPCON_SYS_PATH%%\OpconServiceDeactivate.bat "%Service%""
) else (
  .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:120 /User:Privileged /Command:"cmd /c %%OPCON_SYS_PATH%%\OpconServiceDeactivate.bat "%Service%"" /Function:RunProcess /AppName:%OCPENV_DEPLOY_CERTAPPNAME%
)
set OCP_ErrorLevel=%ERRORLEVEL%
if %OCP_ErrorLevel% GEQ 20000 goto Error2
if %OCP_ErrorLevel% EQU 9 goto Error3
if %OCP_ErrorLevel% EQU 1 (
  echo.
  echo.
.\cecho {0C}***************************************************************** {\n}{default}
.\cecho {0C}                                                                  {\n}{default}
.\cecho {0C}This functionality is not supported by your target system.        {\n}{default}
.\cecho {0C}                                                                  {\n}{default}
.\cecho {0A}Please update your target system with an image V1.7 or newer or   {\n}{default}
.\cecho {0A}run actual QFE's from OpCon server on your target system.         {\n}{default}
.\cecho {0C}                                                                  {\n}{default}
.\cecho {0C}***************************************************************** {\n}{default}
  echo.
  pause
  goto End
)

goto End

:Error
call .\ErrorOutput.Bat "%Err%" %OCP_ErrorLevel% "%0" 
goto End

:Error2
call .\ErrorOutput.Bat "please refer console message above" %OCP_ErrorLevel% "%0" 
goto End

:Error3
call .\ErrorOutput.Bat "Service cannot be deactivated because write filter is enabled" %OCP_ErrorLevel% "%0" 
goto End

:End
endlocal & set OCP_ErrorLevel=%OCP_ErrorLevel%
popd

rem transfer error level to caller
exit /B %OCP_ErrorLevel%
