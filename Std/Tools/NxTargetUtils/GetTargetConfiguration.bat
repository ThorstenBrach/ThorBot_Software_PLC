rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   GetTargetConfiguration.Bat                           */
rem *    Project       :   Nexeed Automation Control plus batch                 */
rem *    Date          :   16.07.2020                                           */
rem *    Version       :   V2.01                                                */
rem *    Author        :   car2fe                                               */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - reads target configuration file from target                          */
rem *      parameters %1 - prefix for environment                               */
rem *                 %2 - hostname                                             */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Moduleversions                                                         */
rem *    - V2.01  16.07.2020 - car2fe                                           */
rem *      replaced OES with CpStudio                                           */
rem *    - V2.00  30.06.2020 - car2fe                                           */
rem *      switch to Nexeed (opdc -> nxdc, ophc -> nxhc)                        */
rem *    - V1.10  15.08.2019 - car2fe                                           */
rem *      added target check for dual mode targets (HMI/PLC)                   */
rem *    - V1.00  13.03.2014 - car2fe                                           */
rem *      initial version                                                      */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
pushd %~dp0

rem take over command line parameters
set OCPTMPGTC_Hostname=%1
set OCPTMPGTC_Prefix=%2

rem check if hostname is defined
if not defined OCPTMPGTC_Hostname (
  set OCPTMPGTC_Err=parameter error - caller did not provide hostname
  set OCP_ErrorLevel=1
  goto Error
)
rem check if prefix is defined
if not defined OCPTMPGTC_Prefix (
  set OCPTMPGTC_Err=parameter error - caller did not provide prefix
  set OCP_ErrorLevel=1
  goto Error
)

rem check if configuration exists
set OCPTMPGTC_CfgFile=\\%OCPTMPGTC_Hostname%\OpconApp$\SystemConfig\System.Dat
if not exist "%OCPTMPGTC_CfgFile%" (
  set OCPTMPGTC_Err=configuration file '%OCPTMPGTC_CfgFile%' does not exist
  set OCP_ErrorLevel=1
  goto Error
)

rem set environment variables
for /f "tokens=1,2 delims==" %%i in (%OCPTMPGTC_CfgFile%) do (
  set %OCPTMPGTC_Prefix%%%i=%%j
  
  rem save target mode for easier evaluation
  if /i "%%i"=="OPCON_TARGET_MODE" set OCPTMPGTC_TARGET_MODE=%%j
)

rem *************************************************************************
rem Check target mode against CpStudio mode on dual mode targets
rem *************************************************************************

rem A single mode system does not contain the environment variable OPCON_TARGET_MODE
rem A dual mode target sets the environment variable either to OPCON_TARGET_MODE=HMI or OPCON_TARGET_MODE=PLC
if defined OCPTMPGTC_TARGET_MODE (
  rem Check for plausible content on target, must be either PLC or HMI
  if /i not "%OCPTMPGTC_TARGET_MODE%"=="PLC" (
    if /i not "%OCPTMPGTC_TARGET_MODE%"=="HMI" (
      cls
      echo.
      echo.
      echo *******************************************************************************
      echo The target mode variable on the target system is not valid.
      echo.
      echo Allowed values are 'OPCON_TARGET_MODE=PLC' or 'OPCON_TARGET_MODE=HMI'.
      echo Current value is 'OPCON_TARGET_MODE=%OCPTMPGTC_TARGET_MODE%'.
      echo.
      echo *******************************************************************************
      pause
      set OCP_ErrorLevel=1
      goto End
    )
  )

  rem Check if OES/CpStudio is V4.10 or later
  rem OES/CpStudio sets the environment variable OCPENV_DEPLOY_IsPlc to true, if a PLC runtime is present.
  rem OES/CpStudio sets the environment variable OCPENV_DEPLOY_IsPlc to false, if a PLC runtime is not present.
  rem OES/CpStudio version too old, if OCPENV_DEPLOY_IsPlc is not defined.
  rem This may also happen if the target system was updated via an .nxtc file.
  if not defined OCPENV_DEPLOY_IsPlc (
    cls
    echo.
    echo.
    echo *******************************************************************************
    echo The Control plus Studio version for this project on the development system 
    echo seems to be invalid
    echo or 
    echo the target content was updated via an .nxtc file.
    echo.
    echo Please update the Control plus Studio for this project to a version 
    echo greater or equal V5.0
    echo or 
    echo Close the project, reopen it and start deployment again.
    echo.
    echo *******************************************************************************
    pause
    set OCP_ErrorLevel=1
    goto End
  )

  rem Check for plausible content of OCPENV_DEPLOY_IsPlc, must be either True or False
  if /i not "%OCPENV_DEPLOY_IsPlc%"=="True" (
    if /i not "%OCPENV_DEPLOY_IsPlc%"=="False" (
      cls
      echo.
      echo.
      echo *******************************************************************************
      echo The deploy configuration file '%OCPENV_DEPLOY_Filename%.nxdc' is not valid.
      echo Allowed values are
      echo ^<DeployOption envVar="%%IsPlc%%"^>True^</DeployOption^> or.
      echo ^<DeployOption envVar="%%IsPlc%%"^>False^</DeployOption^>.
      echo.
      echo Current value is
      echo ^<DeployOption envVar="%%IsPlc%%"^>%OCPENV_DEPLOY_IsPlc%^</DeployOption^>.
      echo.
      echo *******************************************************************************
      pause
      set OCP_ErrorLevel=1
      goto End
    )
  )

  rem Check for consistency between target and OES configuration
  rem OES : PLC <> target : HMI
  if /i "%OCPENV_DEPLOY_IsPlc%"=="True" (
    if /i "%OCPTMPGTC_TARGET_MODE%"=="HMI" (
      cls
      echo.
      echo.
      echo *******************************************************************************
      echo Configuration mismatch between CpStudio and target system.
      echo CpStudio project contains a PLC runtime, target is configured as HMI system.
      echo.
      echo Remove PLC runtime from CpStudio project or configure target as PLC system.
      echo.
      echo *******************************************************************************
      pause
      set OCP_ErrorLevel=1
      goto End
    )
  )

  rem Check for consistency between target and OES configuration
  rem OES : HMI <> target : PLC
  if /i "%OCPENV_DEPLOY_IsPlc%"=="False" (
    if /i "%OCPTMPGTC_TARGET_MODE%"=="PLC" (
      cls
      echo.
      echo.
      echo *******************************************************************************
      echo Configuration mismatch between CpStudio and target system.
      echo CpStudio project contains no PLC runtime, target is configured as PLC system.
      echo.
      echo Add a PLC runtime to CpStudio project or configure target as HMI system.
      echo.
      echo *******************************************************************************
      pause
      echo.
      set OCP_ErrorLevel=1
      goto End
    )
  )
)

goto End

:Error
call .\ErrorOutput.Bat "%OCPTMPGTC_Err%" %OCP_ErrorLevel% "%0" 
goto End

:End
popd

rem cleanup environment variables
for /F "tokens=1 delims==" %%i in ('set OCPTMPGTC_') do set %%i=

rem transfer error level to caller
exit /B %OCP_ErrorLevel%
