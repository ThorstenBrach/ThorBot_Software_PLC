rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   TargetFbwfEnableStd.Bat                              */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *    Date          :   04.09.2020                                           */
rem *    Version       :   V2.10                                                */
rem *    Author        :   car2fe                                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - Enable File Based Write Filter on target system and restart system   */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    parameters : %1 - hostname                                             */
rem *                                                                           */
rem *    errorlevel :  0 - command finished with success                        */
rem *                  1 - invalid parameter (batch does not exist on target)   */
rem *                 10 - caller did not provide argument                      */
rem *              30000 - UWF is not supported                                 */
rem *              30001 - UWF is not installed                                 */
rem *              30002 - UWF is already enabled                               */
rem *              other - OS error                                             */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Moduleversions                                                         */
rem *    - V2.10  04.09.2020 - car2fe                                           */
rem *      increased timeout 20s -> 120 for slow systems                        */
rem *    - V2.00  30.06.2020 - car2fe                                           */
rem *      switch to Nexeed environment                                         */
rem *        Opcon.RAT -> Nexeed.RAT                                            */
rem *    - V1.00  30.03.2015 - car2fe                                           */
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
rem disconnect network shares (because of restart)
call .\TargetSharesUnmapStd.Bat %Hostname%

rem run remote command
rem run remote command
if defined OCPENV_DEPLOY_RAT_LEGACY (
  .\OpCon.RAT\OpCon.RAT.Exec                          /Host:%Hostname% /Timeout:120 /User:Privileged /Command:"cmd /c %%OPCON_SYS_PATH%%\OpconFbwfEnable.bat"
) else (
  .\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.exe /Host:%Hostname% /Timeout:120 /User:Privileged /Command:"cmd /c %%OPCON_SYS_PATH%%\OpconFbwfEnable.bat" /Function:RunProcess /AppName:%OCPENV_DEPLOY_CERTAPPNAME%
)
set OCP_ErrorLevel=%ERRORLEVEL%
if %OCP_ErrorLevel% EQU 30000 (
  echo.
  echo.
.\cecho {0C}***************************************************************** {\n}{default}
.\cecho {0C}                                                                  {\n}{default}
.\cecho {0C}The UWF functionality is not supported on your target system.     {\n}{default}
.\cecho {0C}                                                                  {\n}{default}
.\cecho {0C}***************************************************************** {\n}{default}
  echo.
  pause
  goto End
)

if %OCP_ErrorLevel% EQU 30001 (
  echo.
  echo.
.\cecho {0C}***************************************************************** {\n}{default}
.\cecho {0C}                                                                  {\n}{default}
.\cecho {0C}The UWF functionality is not installed on your target system.     {\n}{default}
.\cecho {0C}                                                                  {\n}{default}
.\cecho {0C}***************************************************************** {\n}{default}
  echo.
  pause
  goto End
)

if %OCP_ErrorLevel% EQU 30002 (
  echo.
  echo.
.\cecho {0C}***************************************************************** {\n}{default}
.\cecho {0C}                                                                  {\n}{default}
.\cecho {0C}The write filter is already enabled on your target system.        {\n}{default}
.\cecho {0C}                                                                  {\n}{default}
.\cecho {0C}***************************************************************** {\n}{default}
  echo.
  pause
  goto End
)

if %OCP_ErrorLevel% EQU 1 (
  echo.
  echo.
.\cecho {0C}***************************************************************** {\n}{default}
.\cecho {0C}                                                                  {\n}{default}
.\cecho {0C}This functionality is not supported on your target system.        {\n}{default}
.\cecho {0C}                                                                  {\n}{default}
.\cecho {0C}***************************************************************** {\n}{default}
  echo.
  pause
  goto End
)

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
