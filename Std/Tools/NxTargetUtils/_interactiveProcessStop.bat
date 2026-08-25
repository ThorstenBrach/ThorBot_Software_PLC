rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   _interactiveProcessStop.Bat                          */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *    Date          :   30.06.2020                                           */
rem *    Version       :   V2.00                                                */
rem *    Author        :   car2fe                                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - Stops an interactive process on target system                        */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    parameters   %1 - hostname                                             */
rem *                 %2 - username                                             */
rem *                 %3 - password                                             */
rem *                 %4 - process to stop                                      */
rem *                 %5 - timeout in seconds                                   */
rem *                 %6 - optional : additional parameter for taskkill command */
rem *                      or ForceAfterTimeout                                 */
rem *                                                                           */
rem *    errorlevel :  0 - process was running and is stopped now               */
rem *                  1 - process was not running                              */
rem *                  2 - process was running and cannot be stopped            */
rem *                  3 - invalid parameter                                    */
rem *                 10 - caller did not provide argument                      */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Moduleversions                                                         */
rem *    - V2.00  30.06.2020 - car2fe                                           */
rem *      switch to Nexeed environment                                         */
rem *        Opcon.RAT -> Nexeed.RAT                                            */
rem *    - V1.01  09.08.2016 - car2fe                                           */
rem *      batch did not stop on errorlevel GEQ 2                               */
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
set Process=%4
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
rem check if process is defined
if not defined Process (
  set Err=parameter error - caller did not provide process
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

if /i "%6"=="ForceAfterTimeout" (
  goto ForceAfterTimeout
)

if defined OCPENV_DEPLOY_RAT_LEGACY (
  .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:%CommTimeout% /User:Active /Command:"cmd /c %%OPCON_SYS_PATH%%\OpconInteractiveProcessStop.bat %Process% %Timeout% %6"
) else (
  .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:%CommTimeout% /User:Active /Command:"cmd /c %%OPCON_SYS_PATH%%\OpconInteractiveProcessStop.bat %Process% %Timeout% %6" /Function:RunProcess /AppName:%OCPENV_DEPLOY_CERTAPPNAME%
)
set OCP_ErrorLevel=%ERRORLEVEL%
if %OCP_ErrorLevel% GEQ 20000 goto Error2
if %OCP_ErrorLevel% GEQ 2 goto Error

goto End

:ForceAfterTimeout

if defined OCPENV_DEPLOY_RAT_LEGACY (
  .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:%CommTimeout% /User:Active /Command:"cmd /c %%OPCON_SYS_PATH%%\OpconInteractiveProcessStop.bat %Process% %Timeout%"
) else (
  .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:%CommTimeout% /User:Active /Command:"cmd /c %%OPCON_SYS_PATH%%\OpconInteractiveProcessStop.bat %Process% %Timeout%" /Function:RunProcess /AppName:%OCPENV_DEPLOY_CERTAPPNAME%
)
set OCP_ErrorLevel=%ERRORLEVEL%
if %OCP_ErrorLevel% GEQ 20000 goto Error2
if %OCP_ErrorLevel% GEQ 3 goto Error
if %OCP_ErrorLevel% EQU 2 (
  if defined OCPENV_DEPLOY_RAT_LEGACY (
    .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:%CommTimeout% /User:Active /Command:"cmd /c %%OPCON_SYS_PATH%%\OpconInteractiveProcessStop.bat %Process% %Timeout% /f"
  ) else (
    .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:%CommTimeout% /User:Active /Command:"cmd /c %%OPCON_SYS_PATH%%\OpconInteractiveProcessStop.bat %Process% %Timeout% /f" /Function:RunProcess /AppName:%OCPENV_DEPLOY_CERTAPPNAME%
  )
)
set OCP_ErrorLevel=%ERRORLEVEL%
if %OCP_ErrorLevel% GEQ 20000 goto Error2
if %OCP_ErrorLevel% GEQ 2 goto Error

goto End

:Error
if %OCP_ErrorLevel% EQU 2 (
  call .\ErrorOutput.Bat "The process %Process% did not finish within timeout interval (%Timeout% s)" %OCP_ErrorLevel% "%0"
) else (
  call .\ErrorOutput.Bat "Error stopping %Process%" %OCP_ErrorLevel% "%0"
)
goto End

:Error2
call .\ErrorOutput.Bat "please refer console message above" %OCP_ErrorLevel% "%0" 
goto End

:End
endlocal & set OCP_ErrorLevel=%OCP_ErrorLevel%
popd

rem transfer error level to caller
exit /B %OCP_ErrorLevel%
