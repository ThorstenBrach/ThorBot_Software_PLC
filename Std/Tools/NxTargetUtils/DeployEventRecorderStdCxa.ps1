# ------------------------------------------------------------------------- #
#                                                                           #
#    Copyright (c) 2025 Robert Bosch Manufacturing Solutions GmbH           #
#    All rights reserved.                                                   #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Filename      :   DeployEventRecorderStdCxa.ps1                        #
#    Project       :   Nexeed Automation Control plus                       #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Short description                                                      #
#    - Deploys EventRecorder to target system                               #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Moduleversions                                                         #
#    - V1.00  06.05.2025 - tah7si                                           #
#      initial version                                                      #
#                                                                           #
# ------------------------------------------------------------------------- #

# Include common definitions
Using Module .\DeployCommon.psm1
#$VerbosePreference = 'Continue'

# Get deploy flags (powershell)
[bool] $DeployApp  = [DeployConfiguration]::GetFlag('EventRecorderApp')
[bool] $DeployConfig  = [DeployConfiguration]::GetFlag('EventRecorderConfig')

# Debug settings
#[bool] $DeployStd = $false
#[bool] $DeployCfg = $false
#[bool] $DeployIfRequired = $true
#[bool] $DeployForceUpdate = $false

# Check if we have anything to do
if ( (-not $DeployApp) -and (-not $DeployConfig))
{
  exit [ErrorCode]::NO_ERROR
}

# Get project configuration
$prjCfg = [ProjectConfiguration]::new()

# Include debug settings
#. $PSScriptRoot\DebugSettings.ps1
$prjCfg.Dump()

# Check if project configuration is valid
if (-not $prjCfg.IsValid())
{
  WriteErrorMessage "Internal error : project configuration is invalid!"
  exit [int] [ErrorCode]::PRJCFG_INVALID
}

$startTime = Get-Date

# ------------------------------------------------------------------------- #
# Deploy app
# ------------------------------------------------------------------------- #
if ($DeployApp)
{
  Write-Host "Install App ... " 
  & .\InstallSnap.ps1 -AppDir "$($prjCfg.StdPath)\EventRecorderCxa" -Hostname $prjCfg.Host.Hostname -Username $prjCfg.Host.Username -Passwrd $prjCfg.Host.Password -Port $prjCfg.Host.Port
  if ($LASTEXITCODE -ge 1) { exit $LASTEXITCODE }
  Write-Host "OK" -ForegroundColor Green
}

if($DeployApp -and $DeployConfig){
  Write-Host "Wait till service is running"
  Start-Sleep -Milliseconds 2000
}

# ------------------------------------------------------------------------- #
# Deploy configuration
# ------------------------------------------------------------------------- #
if ($DeployConfig)
{
  Write-Host "Deploy configuration ... " 
  & "$($prjCfg.StdPath)\Tools\NxTargetUtils\DeployEventRecorderConfigCxa.ps1" -LocalPath "$($prjCfg.ProjectPath)\EventRecorder" -Hostname $prjCfg.Host.Hostname -Username $prjCfg.Host.Username -Passwrd $prjCfg.Host.Password -Port $prjCfg.Host.Port -DeployConfig $DeployConfig
  if ($LASTEXITCODE -ge 1) { exit $LASTEXITCODE }
  Write-Host "OK" -ForegroundColor Green
}

$endTime = Get-Date
Write-Host "Component successfully updated - Elapsed time : $(($endTime - $startTime).ToString('hh\:mm\:ss\.fff'))"
Write-Host ""

#WaitForKey

exit [int] [ErrorCode]::NO_ERROR
