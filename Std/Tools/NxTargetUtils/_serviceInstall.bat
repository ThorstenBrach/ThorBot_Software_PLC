rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   _serviceInstall.Bat                                  */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *    Date          :   30.06.2020                                           */
rem *    Version       :   V2.00                                                */
rem *    Author        :   car2fe                                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - Installs an operating system service                                 */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    parameters   %1 - hostname                                             */
rem *                 %2 - username                                             */
rem *                 %3 - password                                             */
rem *                 %4 - service executable including (target) path           */
rem *                 %5 - timeout in seconds                                   */
rem *                                                                           */
rem *    errorlevel :  0 - service installed                                    */
rem *                  1 - invalid parameter (batch does not exist on target)   */
rem *                  2 - service cannot be stopped (error)                    */
rem *                  3 - service cannot be stopped (timeout finished)         */
rem *                  4 - service cannot be uninstalled                        */
rem *                  5 - service cannot be installed                          */
rem *                  6 - service cannot be started                            */
rem *                  9 - write filter is active, service cannot be installed  */
rem *                 10 - caller did not provide argument                      */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Moduleversions                                                         */
rem *    - V2.00  30.06.2020 - car2fe                                           */
rem *      switch to Nexeed environment                                         */
rem *        Opcon.RAT -> Nexeed.RAT                                            */
rem *    - V1.10  30.03.2014 - car2fe                                           */
rem *      added error message for enabled write filter                         */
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
set Service=%4
set Timeout=%5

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
rem check if timeout is defined
if not defined Timeout (
  set Err=parameter error - caller did not provide timeout
  set OCP_ErrorLevel=10
  goto Error
)

rem run remote command
set CommTimeout=%Timeout%
set /a CommTimeout+=20
if defined OCPENV_DEPLOY_RAT_LEGACY (
  .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:%CommTimeout% /User:Privileged /Command:"cmd /c %%OPCON_SYS_PATH%%\OpconServiceInstall.bat %Service% %Timeout%"
) else (
  .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:%CommTimeout% /User:Privileged /Command:"cmd /c %%OPCON_SYS_PATH%%\OpconServiceInstall.bat %Service% %Timeout%" /Function:RunProcess /AppName:%OCPENV_DEPLOY_CERTAPPNAME%
)
set OCP_ErrorLevel=%ERRORLEVEL%
if %OCP_ErrorLevel% GEQ 20000 goto Error2
if %OCP_ErrorLevel% EQU 9 goto Error3
goto End

:Error
call .\ErrorOutput.Bat "%Err%" %OCP_ErrorLevel% "%0" 
goto End

:Error2
call .\ErrorOutput.Bat "please refer console message above" %OCP_ErrorLevel% "%0" 
goto End

:Error3
call .\ErrorOutput.Bat "Service cannot be installed because write filter is enabled" %OCP_ErrorLevel% "%0" 
goto End

:End
endlocal & set OCP_ErrorLevel=%OCP_ErrorLevel%
popd

rem transfer error level to caller
exit /B %OCP_ErrorLevel%
