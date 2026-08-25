# ------------------------------------------------------------------------- #
#                                                                           #
#    Copyright (c) 2025 Robert Bosch Manufacturing Solutions GmbH           #
#    All rights reserved.                                                   #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Filename      :   DeployLicServerStdCxa.ps1                            #
#    Project       :   Nexeed Automation Control plus                       #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Short description                                                      #
#    - Deploys LicenseServer to target system                               #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Moduleversions                                                         #
#    - V1.00  07.05.2025 - tah7si                                           #
#      initial version                                                      #
#                                                                           #
# ------------------------------------------------------------------------- #

# Include common definitions
Using Module .\DeployCommon.psm1

# Get deploy flags (powershell)
[bool] $DeployApp  = [DeployConfiguration]::GetFlag('LicServerApp') -or [DeployConfiguration]::GetFlag('LicServerStd')

# Debug settings
#[bool] $DeployStd = $false
#[bool] $DeployCfg = $false
#[bool] $DeployIfRequired = $true
#[bool] $DeployForceUpdate = $false

# Check if we have anything to do
if ( -not $DeployApp )
{
   exit [ErrorCode]::NO_ERROR
}

# Get project configuration
$prjCfg = [ProjectConfiguration]::new()

# Include debug settings
#. $PSScriptRoot\DebugSettings.ps1
#$prjCfg.Dump()

# Check if project configuration is valid
if (-not $prjCfg.IsValid())
{
  WriteErrorMessage "Internal error : project configuration is invalid !!"
  exit [int] [ErrorCode]::PRJCFG_INVALID
}

$startTime = Get-Date

# ------------------------------------------------------------------------- #
# Deploy app
# ------------------------------------------------------------------------- #
if ($DeployApp)
{
  Write-Host "Install App ... "
  & .\InstallSnap.ps1 -AppDir "$($prjCfg.StdPath)\LicServerCxa" -Hostname $prjCfg.Host.Hostname -Username $prjCfg.Host.Username -Passwrd $prjCfg.Host.Password -Port $prjCfg.Host.Port
  if ($LASTEXITCODE -ge 1) { exit $LASTEXITCODE }
  Write-Host "OK" -ForegroundColor Green
}

$endTime = Get-Date
Write-Host "Component successfully updated - Elapsed time : $(($endTime - $startTime).ToString('hh\:mm\:ss\.fff'))"
Write-Host ""

#WaitForKey

exit [int] [ErrorCode]::NO_ERROR
