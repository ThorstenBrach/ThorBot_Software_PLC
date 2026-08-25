@echo off

pushd %~dp0
if "%OPCON_TARGET_MODE%"=="HMI" (
  call .\NexeedSystemStartup_HMI.Bat
) else (
  call .\NexeedSystemStartup_PLC.Bat
)
popd
