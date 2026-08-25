rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   TargetRdpDisableStd.Bat                              */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *    Date          :   30.06.2020                                           */
rem *    Version       :   V2.00                                                */
rem *    Author        :   car2fe                                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - Disable remote desktop connection on target system                   */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    parameters : %1 - hostname                                             */
rem *                                                                           */
rem *    errorlevel :  0 - command finished with success                        */
rem *                  1 - invalid parameter (batch does not exist on target)   */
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
rem *      added error message for not supported                                */
rem *    - V1.00  19.02.2015 - car2fe                                           */
rem *      initial version                                                      */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
pushd %~dp0
setlocal

rem uncomment this line for deployment/running commands via legacy RAT service
rem set OCPENV_DEPLOY_RAT_LEGACY=1

rem application name for certificate
set OCPENV_DEPLOY_CERTAPPNAME="ControlPlusStudio(RAT)"

rem take over command line parameters
set Hostname=%1

rem check if hostname is defined
if not defined Hostname (
  set Err=parameter error - caller did not provide hostname
  set OCP_ErrorLevel=10
  goto Error
)

rem run remote command
if defined OCPENV_DEPLOY_RAT_LEGACY (
  .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:20 /User:Privileged /Command:"cmd /c %%OPCON_SYS_PATH%%\OpconRdpDisable.bat"
) else (
  .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:20 /User:Privileged /Command:"cmd /c %%OPCON_SYS_PATH%%\OpconRdpDisable.bat" /Function:RunProcess /AppName:%OCPENV_DEPLOY_CERTAPPNAME%
)
set OCP_ErrorLevel=%ERRORLEVEL%
if %OCP_ErrorLevel% GEQ 20000 goto Error2
if %OCP_ErrorLevel% EQU 1 (
  echo.
  echo.
.\cecho {0C}***************************************************************** {\n}{default}
.\cecho {0C}                                                                  {\n}{default}
.\cecho {0C}This functionality is not supported on your target system.        {\n}{default}
.\cecho {0C}                                                                  {\n}{default}
.\cecho {0A}Please update your target system with an image V1.8 or newer or   {\n}{default}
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

:End
endlocal & set OCP_ErrorLevel=%OCP_ErrorLevel%
popd

rem transfer error level to caller
exit /B %OCP_ErrorLevel%
