rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   TargetOsLogoffStd.Bat                                */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *    Date          :   30.06.2020                                           */
rem *    Version       :   V2.00                                                */
rem *    Author        :   car2fe                                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - Initiate a logoff of current user from operating system on target    */
rem *      system                                                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    parameters : %1 - hostname                                             */
rem *                                                                           */
rem *    errorlevel :  0   - command finished with success                      */
rem *                  <>0 - command finished with error                        */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Moduleversions                                                         */
rem *    - V2.00  30.06.2020 - car2fe                                           */
rem *      switch to Nexeed environment                                         */
rem *        Opcon.RAT -> Nexeed.RAT                                            */
rem *    - V1.00  13.03.2014 - car2fe                                           */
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
  set OCP_ErrorLevel=1
  goto Error
)

rem disconnect network shares
call .\TargetSharesUnmapStd.Bat %Hostname%

rem run remote command
if defined OCPENV_DEPLOY_RAT_LEGACY (
  .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:20 /User:Active /Command:"cmd /c %%OPCON_SYS_PATH%%\OpconOsLogoff.bat"
) else (
  .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:20 /User:Active /Command:"cmd /c %%OPCON_SYS_PATH%%\OpconOsLogoff.bat" /Function:RunProcess /AppName:%OCPENV_DEPLOY_CERTAPPNAME%
)
set OCP_ErrorLevel=%ERRORLEVEL%
if %OCP_ErrorLevel% GEQ 20000 goto Error2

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
