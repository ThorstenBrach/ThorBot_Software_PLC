@echo off
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   TargetOsLogoff.Bat                                   */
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
rem *    parameters : %1 - optional : configuration file (*.nxhc or *.nxdc)     */
rem *                                                                           */
rem *    errorlevel :  0   - command finished with success                      */
rem *                  <>0 - command finished with error                        */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Moduleversions                                                         */
rem *    - V2.00  30.06.2020 - car2fe                                           */
rem *      switch to Nexeed environment                                         */
rem *        opdc -> nxdc                                                       */
rem *        ophc -> nxhc                                                       */
rem *        .\..\..\Std\Tools\TargetUtils -> .\..\..\Std\Tools\NxTargetUtils   */
rem *    - V1.00  13.03.2014 - car2fe                                           */
rem *      initial version                                                      */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
pushd %~dp0

rem check development system environment
call .\..\..\Std\Tools\NxTargetUtils\CheckDevelopmentEnvironment.Bat
if errorlevel 1 goto End

rem get host configuration 
call .\..\..\Std\Tools\NxTargetUtils\GetHostConfiguration.Bat "%~dp0" OCPENV_CONNECT_ "%~dpnx1"
if errorlevel 1 goto End

rem connect to target system via IPC$
call .\..\..\Std\Tools\NxTargetUtils\IpcConnect.Bat %OCPENV_CONNECT_Hostname% %OCPENV_CONNECT_Username% %OCPENV_CONNECT_Password%
if errorlevel 1 goto End

rem call standard batch
call .\..\..\Std\Tools\NxTargetUtils\TargetOsLogoffStd.Bat %OCPENV_CONNECT_Hostname%
if errorlevel 1 goto End

rem disconnect from target system
call .\..\..\Std\Tools\NxTargetUtils\IpcDisconnect.Bat %OCPENV_CONNECT_Hostname%
if errorlevel 1 goto End

:End
popd

