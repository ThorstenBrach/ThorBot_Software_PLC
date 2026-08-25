# ------------------------------------------------------------------------- #
#                                                                           #
#    Copyright (c) 2025 Robert Bosch Manufacturing Solutions GmbH           #
#    All rights reserved.                                                   #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Filename      :   DeployDataSetAccessStdCxa.ps1                        #
#    Project       :   Nexeed Automation Control plus                       #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Short description                                                      #
#    - Deploys DataSetAccess to target system                               #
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
[bool] $DeployApp  = [DeployConfiguration]::GetFlag('DataSetAccessApp')
[bool] $DeployConfig  = [DeployConfiguration]::GetFlag('DataSetAccessConfig')


# Get deploy flags (optional)
[bool] $CleanupCfg = [DeployConfiguration]::GetFlag('DataSetAccessCleanup')

# Debug settings
#[bool] $DeployStd = $false
#[bool] $DeployCfg = $false
#[bool] $DeployIfRequired = $true
#[bool] $DeployForceUpdate = $false

# Check if we have anything to do
if ( (-not $DeployApp) -and (-not $DeployConfig) -and (-not $CleanupCfg))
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
  Write-Host "Install App ... " -NoNewline
  & .\InstallSnap.ps1 -AppDir "$($prjCfg.StdPath)\DataSetAccessCxa" -Hostname $prjCfg.Host.Hostname -Username $prjCfg.Host.Username -Passwrd $prjCfg.Host.Password -Port $prjCfg.Host.Port
  if ($LASTEXITCODE -ge 1) { exit $LASTEXITCODE }
  Write-Host "OK" -ForegroundColor Green
}

# ------------------------------------------------------------------------- #
# Clean up configuration files and deploy configuration
# ------------------------------------------------------------------------- #
if ($CleanupCfg -or $DeployConfig)
{
  Write-Host "Clean up configuration files and deploy configuration ... " 
  & "$($prjCfg.StdPath)\Tools\NxTargetUtils\DeployDataSetAccessConfigCxa.ps1" -LocalPath "$($prjCfg.ProjectPath)\DataSetAccess\Config" -Hostname $prjCfg.Host.Hostname -Username $prjCfg.Host.Username -Passwrd $prjCfg.Host.Password -Port $prjCfg.Host.Port -DeployConfig $DeployConfig -DeleteConfig $CleanupCfg
  if ($LASTEXITCODE -ge 1) { exit $LASTEXITCODE }
  Write-Host "OK" -ForegroundColor Green
}

$endTime = Get-Date
Write-Host "Component successfully updated - Elapsed time : $(($endTime - $startTime).ToString('hh\:mm\:ss\.fff'))"
Write-Host ""

#WaitForKey

exit [int] [ErrorCode]::NO_ERROR
