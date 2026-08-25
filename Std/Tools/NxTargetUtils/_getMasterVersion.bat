rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   _getMasterVersion.Bat                                */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *    Date          :   30.06.2020                                           */
rem *    Version       :   V2.00                                                */
rem *    Author        :   car2fe                                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - Get version of master image                                          */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    parameters   %1 - hostname                                             */
rem *                 %2 - username                                             */
rem *                 %3 - password                                             */
rem *                                                                           */
rem *    errorlevel :  major * 65536 + minor                                    */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Moduleversions                                                         */
rem *    - V2.00  30.06.2020 - car2fe                                           */
rem *      switch to Nexeed environment                                         */
rem *        Opcon.RAT -> Nexeed.RAT                                            */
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

rem run remote command
if defined OCPENV_DEPLOY_RAT_LEGACY (
  .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:60 /User:Privileged /Command:"cmd /c %%OPCON_SYS_PATH%%\OpconGetMasterVersion.bat"
) else (
  .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:60 /User:Privileged /Command:"cmd /c %%OPCON_SYS_PATH%%\OpconGetMasterVersion.bat" /Function:RunProcess /AppName:%OCPENV_DEPLOY_CERTAPPNAME%
)
set OCP_ErrorLevel=%ERRORLEVEL%
if %OCP_ErrorLevel% GEQ 65536 goto Continue
if %OCP_ErrorLevel% GEQ 20000 goto Error2
if %OCP_ErrorLevel% EQU 1 (
  echo.
  echo.
.\cecho {0C}***************************************************************** {\n}{default}
.\cecho {0C}                                                                  {\n}{default}
.\cecho {0C}This functionality is not supported on your target system.        {\n}{default}
.\cecho {0C}                                                                  {\n}{default}
.\cecho {0A}Please update your target system with an image V1.7 or newer or   {\n}{default}
.\cecho {0A}run actual QFE's from OpCon server on your target system.         {\n}{default}
.\cecho {0C}                                                                  {\n}{default}
.\cecho {0C}***************************************************************** {\n}{default}
  echo.
  pause
  goto End
)
:Continue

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
