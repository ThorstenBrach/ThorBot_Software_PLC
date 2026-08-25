@echo off

echo ***************************************
echo * Start HMI modulo                    *
echo ***************************************

set Executable=%OPCON_APP_PATH%\HMI\Opcon.HMI.Modulo.Exe
start /d%OPCON_APP_PATH%\HMI %Executable%
set OCP_ErrorLevel=%ERRORLEVEL%
if %OCP_ErrorLevel% geq 1 goto Error
goto End

:Error
set Error=The HMI modulo '%Executable%' cannot be started. Error : %OCP_ErrorLevel%

echo.                            >> %OPCON_APP_PATH%\Logs\StartupShutdown.Log
echo Startup error %DATE% %TIME% >> %OPCON_APP_PATH%\Logs\StartupShutdown.Log
echo %Error%                     >> %OPCON_APP_PATH%\Logs\StartupShutdown.Log

cscript //nologo %OPCON_SYS_PATH%\OpconMsgBox.Vbs "%Error%"

goto End

:End
exit /B %OCP_ErrorLevel%
