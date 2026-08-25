@echo off
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *  Copyright (c) 2020-2023 Robert Bosch Manufacturing Solutions GmbH        */
rem *  All rights reserved.                                                     */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem * Startup file for target system running in PLC mode (TwinCAT specific)     */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem * V1.30  26.07.2023 - car2fe                                                */
rem *   added this header                                                       */
rem * V1.20  16.07.2021 - car2fe                                                */
rem *   removed unnecessary jump to end                                         */
rem * V1.10  10.07.2020 - ukm2fe                                                */
rem *   removed DatAccess from SystemStartup batch                              */
rem * V1.00  08.07.2020 - car2fe                                                */
rem *   initial version                                                         */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
pushd %~dp0

rem application runs on Opcon user account only
if not %USERNAME%==%OPCON_USER_ACCOUNT% goto End

rem start runtime
if not exist %OPCON_APP_PATH%\StartRuntime.Bat goto SkipRuntime
call %OPCON_APP_PATH%\StartRuntime.Bat
if %errorlevel% geq 1 goto End
:SkipRuntime

rem start QCD
if not exist %OPCON_APP_PATH%\StartQcd.Bat goto SkipQcd
call %OPCON_APP_PATH%\StartQcd.Bat
if %errorlevel% geq 1 goto End
:SkipQcd

rem start HMI
if not exist %OPCON_APP_PATH%\StartHmi.Bat goto SkipHmi
call %OPCON_APP_PATH%\StartHmi.Bat
if %errorlevel% geq 1 goto End
:SkipHmi


:End
popd
