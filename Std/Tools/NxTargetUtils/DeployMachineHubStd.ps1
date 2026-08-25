# ------------------------------------------------------------------------- #
#                                                                           #
#    Copyright (c) 2025 Robert Bosch Manufacturing Solutions GmbH           #
#    All rights reserved.                                                   #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Filename      :   DeployMachineHubStd.ps1                              #
#    Project       :   Nexeed Automation Control plus                       #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Short description                                                      #
#    - Deploys MachineHub service to target system                          #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Moduleversions                                                         #
#    - V1.10  05.06.2025 - car2fe                                           #
#      remove all files only with $Remove flag                              #
#    - V1.00  17.03.2025 - car2fe                                           #
#      initial version                                                      #
#                                                                           #
# ------------------------------------------------------------------------- #

# Include common definitions
Using Module .\DeployCommon.psm1

[cmdletbinding()]
Param(
  # Remove component
  [switch] $Remove
)

# Get deploy flags (legacy)
[bool] $DeployStd = [DeployConfiguration]::GetFlag('MachineHubStd')
[bool] $DeployCfg = [DeployConfiguration]::GetFlag('MachineHubConfig')

# Get deploy flags (powershell)
[bool] $DeployIfRequired  = [DeployConfiguration]::GetFlag('MachineHubIfRequired')
[bool] $DeployForceUpdate = [DeployConfiguration]::GetFlag('MachineHubForceUpdate')

# Debug settings
#[bool] $DeployStd = $false
#[bool] $DeployCfg = $false
#[bool] $DeployIfRequired = $true
#[bool] $DeployForceUpdate = $false

# Check if we have anything to do
if ( (-not $DeployStd) -and (-not $DeployCfg) -and (-not $DeployIfRequired) -and (-not $DeployForceUpdate) -and (-not $Remove))
{
  exit [ErrorCode]::NO_ERROR
}

# Reset all deploy flags on remove
if ($Remove)
{
  $DeployStd = $DeployCfg = $DeployIfRequired = $DeployForceUpdate = $false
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

<# Available placeholders
<ProjectPath>       - path on development system <Project>
<ProjectTargetPath> - path on development system <Project\Targets>
<StdPath>           - path on development system <Project\..\Std>
<StdUtilsPath>      - path on development system <Project\..\Std\Tools\NxTargetUtils>
<OpconAppPath>      - path on target system %OPCON_APP_PATH%
<OpconSysPath>"     - path on target system %OPCON_SYS_PATH%
<OpconDataPath>"    - path on target system %OPCON_DATA_PATH% #>

# *************************************************************************
# MachineHub service configuration
# *************************************************************************
$mhs = [ServiceConfiguration]::new($prjCfg)
$mhs.Name        = 'Bosch.Nexeed.Automation.MachineHub.Rest.Api'
$mhs.Executable  = '<OpconAppPath>\MachineHub\Service\Bosch.Nexeed.Automation.MachineHub.Rest.Api.exe'

$configFiles = @('*.xml', '*.json')

# exclude resources folder
$resFolder = @('cs','de','es','fr','it','ja','ko','pl','pt-BR','ru','tr','zh-Hans','zh-Hant')

# Add standard files
$mhs.StdFiles += [FileConfiguration]::new(
  $prjCfg,                               # Project configuration
  $true,                                 # Mirror flag          - robocopy parameter /mir : Mirrors a directory tree, deletes destination files and directories that no longer exist in the source
  $false,                                # Subdirectories flag  - robocopy parameter /s   : Copies subdirectories. This option automatically excludes empty directories.
  $false,                                # Empty flag           - robocopy parameter /e   : Copies subdirectories. This option automatically includes empty directories.
  $false,                                # CRC flag             - use CRC check instead of robocopy for comparison. Use for configuration files only, much slower than robocopy.
  '<StdPath>\MachineHub\Service',        # Source directory (development system)
  '<OpconAppPath>\MachineHub\Service',   # Destination directory (target system)
  @('*.*'),                              # File(s) to include
  @('ServerSettings.xml','Product.ico'), # File(s) to exclude
  @('MachineHub\Config') + $resFolder)   # Directory(es) to exclude

# Add configuration files
$mhs.CfgFiles += [FileConfiguration]::new(
  $prjCfg,                               # Project configuration
  $false,                                # Mirror flag          - robocopy parameter /mir : Mirrors a directory tree, deletes destination files and directories that no longer exist in the source
  $false,                                # Subdirectories flag  - robocopy parameter /s   : Copies subdirectories. This option automatically excludes empty directories.
  $false,                                # Empty flag           - robocopy parameter /e   : Copies subdirectories. This option automatically includes empty directories.
  $true,                                 # CRC flag             - use CRC check instead of robocopy for comparison. Use for configuration files only, much slower than robocopy.
  '<ProjectPath>\MachineHub',            # Source directory (development system)
  '<OpconAppPath>\MachineHub\Config',    # Destination directory (target system)
  $configFiles)                          # File(s) to include

$startTime = Get-Date

# Check file configurations for paths without files
if (-not $Remove)
{
  # Check std file configurations for paths without files
  [ErrorCode] $err = $mhs.CheckEmptyStdPath()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }

  # Check cfg file configurations for paths without files
  [ErrorCode] $err = $mhs.CheckEmptyCfgPath()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
}

if (-not $Remove) {
  WriteMessage "Updating MachineHub"
} else {
  WriteMessage "Removing MachineHub"
}

# Evaluate flags from powershell deployment
if ( $DeployIfRequired -or $DeployForceUpdate )
{
  Write-Host "Check if standard files need an update ... " -NoNewline
  $stdFilesNeedUpdate = $mhs.StdFilesNeedUpdate()
  if ($stdFilesNeedUpdate) { Write-Host "update required" } else { Write-Host "all files up to date" -ForegroundColor Green}

  Write-Host "Check if configuration files need an update ... " -NoNewline
  $cfgFilesNeedUpdate = $mhs.CfgFilesNeedUpdate()
  if ($cfgFilesNeedUpdate) { Write-Host "update required" } else { Write-Host "all files up to date" -ForegroundColor Green}

  Write-Host "Check if service is running ... " -NoNewline
  $serviceIsRunning = $mhs.IsRunning()
  if (-not $serviceIsRunning) { Write-Host "service is not running" } else { Write-Host "service is running" -ForegroundColor Green}

  # Check if we have to do anything
  if ( (-not $stdFilesNeedUpdate) -and (-not $cfgFilesNeedUpdate) -and $serviceIsRunning -and (-not $DeployForceUpdate) )
  {
    Write-Host "Everything is up to date -> " -NoNewline
    Write-Host "nothing to do" -ForegroundColor Green
  }
  else
  {
    if ($DeployForceUpdate)
    {
      Write-Host "Update is forced"
      $DeployStd = $true
      $DeployCfg = $true
    }
    if (-not $serviceIsRunning) { $DeployStd = $true }
    if ($stdFilesNeedUpdate)    { $DeployStd = $true }
    if ($cfgFilesNeedUpdate)    { $DeployCfg = $true }
  }
}

# ------------------------------------------------------------------------- #
# Uninstall service
# ------------------------------------------------------------------------- #
if ($DeployStd -or $Remove)
{
  Write-Host "Uninstalling service ... " -NoNewline
  [ErrorCode] $err = $mhs.Uninstall()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
  Write-Host "OK" -ForegroundColor Green
}

# ------------------------------------------------------------------------- #
# Remove files
# ------------------------------------------------------------------------- #
if ($Remove)
{
  Write-Host "Removing files ... " -NoNewline
  $std = Split-Path -Path $mhs.StdFiles[0].DstPath -Parent
  if (Test-Path -Path $std) { Remove-Item -Path $std -Recurse -Force }
  Write-Host "OK" -ForegroundColor Green
}

# ------------------------------------------------------------------------- #
# Deploy standard files
# ------------------------------------------------------------------------- #
if ($DeployStd)
{
  Write-Host "Deploying standard files ... " -NoNewline
  [ErrorCode] $err = $mhs.CopyStdFiles()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
  Write-Host "OK" -ForegroundColor Green
}

# ------------------------------------------------------------------------- #
# Deploy configuration files
# ------------------------------------------------------------------------- #
if ($DeployCfg)
{
  Write-Host "Deploying configuration files ... " -NoNewline
  [ErrorCode] $err = $mhs.CopyCfgFiles()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
  Write-Host "OK" -ForegroundColor Green
}

# ------------------------------------------------------------------------- #
# Install service
# ------------------------------------------------------------------------- #
if ($DeployStd)
{
  Write-Host "Installing service ... " -NoNewline
  [ErrorCode] $err = $mhs.Install()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
  Write-Host "OK" -ForegroundColor Green
}

$endTime = Get-Date
Write-Host "Component successfully updated - Elapsed time : $(($endTime - $startTime).ToString('hh\:mm\:ss\.fff'))"
Write-Host ""

#WaitForKey

exit [int] [ErrorCode]::NO_ERROR
