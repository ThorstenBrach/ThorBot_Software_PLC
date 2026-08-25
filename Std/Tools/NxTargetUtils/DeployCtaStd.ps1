# ------------------------------------------------------------------------- #
#                                                                           #
#    Copyright (c) 2025 Robert Bosch Manufacturing Solutions GmbH           #
#    All rights reserved.                                                   #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Filename      :   DeployCtaStd.ps1                                     #
#    Project       :   Nexeed Automation Control plus                       #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Short description                                                      #
#    - Deploys CycleTimeAssist service to target system                     #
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
[bool] $DeployStd = [DeployConfiguration]::GetFlag('CtaStd')
[bool] $DeployCfg = [DeployConfiguration]::GetFlag('CtaConfig')

# Get deploy flags (powershell)
[bool] $DeployIfRequired  = [DeployConfiguration]::GetFlag('CtaIfRequired')
[bool] $DeployForceUpdate = [DeployConfiguration]::GetFlag('CtaForceUpdate')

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
# SQL Server (only for activation, check)
# *************************************************************************
$sql = [ServiceConfiguration]::new($prjCfg)
$sql.Name = 'mssql$sqlexpress'

# *************************************************************************
# Cycle Time Assist Configuration
# *************************************************************************
$cta = [ServiceConfiguration]::new($prjCfg)
$cta.Name        = 'Bosch.Nexeed.Automation.CycleTimeAssist'
$cta.Executable  = '<OpconAppPath>\Cta\Bosch.Nexeed.Automation.CycleTimeAssist.exe'
$cta.InstallUtil = '<OpconAppPath>\Cta\InstallUtil.exe'

$configFiles = @('Cta.XML')

# Add standard files
$cta.StdFiles += [FileConfiguration]::new(
  $prjCfg,                         # Project configuration
  $true,                           # Mirror flag          - robocopy parameter /mir : Mirrors a directory tree, deletes destination files and directories that no longer exist in the source
  $false,                          # Subdirectories flag  - robocopy parameter /s   : Copies subdirectories. This option automatically excludes empty directories.
  $false,                          # Empty flag           - robocopy parameter /e   : Copies subdirectories. This option automatically includes empty directories.
  $false,                          # CRC flag             - use CRC check instead of robocopy for comparison. Use for configuration files only, much slower than robocopy.
  '<StdPath>\Cta',                 # Source directory (development system)
  '<OpconAppPath>\Cta',            # Destination directory (target system)
  @('*.*'),                        # File(s) to include
  $configFiles,                    # File(s) to exclude

                                   # Directories to exclude
  @('Config')                      # Present in standard source, do not copy
)

# Add configuration files
$cta.CfgFiles += [FileConfiguration]::new(
  $prjCfg,                         # Project configuration
  $false,                          # Mirror flag          - robocopy parameter /mir : Mirrors a directory tree, deletes destination files and directories that no longer exist in the source
  $false,                          # Subdirectories flag  - robocopy parameter /s   : Copies subdirectories. This option automatically excludes empty directories.
  $false,                          # Empty flag           - robocopy parameter /e   : Copies subdirectories. This option automatically includes empty directories.
  $true,                           # CRC flag             - use CRC check instead of robocopy for comparison. Use for configuration files only, much slower than robocopy.
  '<ProjectPath>\Cta',             # Source directory (development system)
  '<OpconAppPath>\Cta\Config',     # Destination directory (target system)
  $configFiles)                    # File(s) to include

$startTime = Get-Date

# Check file configurations for paths without files
if (-not $Remove)
{
  # Check std file configurations for paths without files
  [ErrorCode] $err = $cta.CheckEmptyStdPath()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }

  # Check cfg file configurations for paths without files
  [ErrorCode] $err = $cta.CheckEmptyCfgPath()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
}

if (-not $Remove) {
  WriteMessage "Updating CycleTimeAssist"
} else {
  WriteMessage "Removing CycleTimeAssist"
}

# Evaluate flags from powershell deployment
if ( $DeployIfRequired -or $DeployForceUpdate )
{
  Write-Host "Check if standard files need an update ... " -NoNewline
  $stdFilesNeedUpdate = $cta.StdFilesNeedUpdate()
  if ($stdFilesNeedUpdate) { Write-Host "update required" } else { Write-Host "all files up to date" -ForegroundColor Green}

  Write-Host "Check if configuration files need an update ... " -NoNewline
  $cfgFilesNeedUpdate = $cta.CfgFilesNeedUpdate()
  if ($cfgFilesNeedUpdate) { Write-Host "update required" } else { Write-Host "all files up to date" -ForegroundColor Green}

  Write-Host "Check if service is running ... " -NoNewline
  $serviceIsRunning = $cta.IsRunning()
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
# Check if SQL Server is installed
# ------------------------------------------------------------------------- #
if ($DeployStd)
{
  if (-not $sql.IsInstalled())
  {
    WriteErrorMessage "SQL Server is not installed on the target system."
    exit [int] [ErrorCode]::SERVICE_NOT_INSTALLED
  }
}

# ------------------------------------------------------------------------- #
# Uninstall service
# ------------------------------------------------------------------------- #
if ($DeployStd -or $Remove)
{
  Write-Host "Uninstalling service ... " -NoNewline
  [ErrorCode] $err = $cta.Uninstall()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
  Write-Host "OK" -ForegroundColor Green
}

# ------------------------------------------------------------------------- #
# Remove files
# ------------------------------------------------------------------------- #
if ($Remove)
{
  Write-Host "Removing files ... " -NoNewline
  $std = $cta.StdFiles[0].DstPath
  if (Test-Path -Path $std) { Remove-Item -Path $std -Recurse -Force }
  Write-Host "OK" -ForegroundColor Green
}

# ------------------------------------------------------------------------- #
# Deploy standard files
# ------------------------------------------------------------------------- #
if ($DeployStd)
{
  Write-Host "Deploying standard files ... " -NoNewline
  [ErrorCode] $err = $cta.CopyStdFiles()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
  Write-Host "OK" -ForegroundColor Green
}

# ------------------------------------------------------------------------- #
# Deploy configuration files
# ------------------------------------------------------------------------- #
if ($DeployCfg)
{
  Write-Host "Deploying configuration files ... " -NoNewline
  [ErrorCode] $err = $cta.CopyCfgFiles()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
  Write-Host "OK" -ForegroundColor Green
}

# ------------------------------------------------------------------------- #
# Install service
# ------------------------------------------------------------------------- #
if ($DeployStd)
{
  Write-Host "Activate SQL server ... " -NoNewline
  [ErrorCode] $err = $sql.Activate()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
  Write-Host "OK" -ForegroundColor Green

  Write-Host "Installing service ... " -NoNewline
  [ErrorCode] $err = $cta.Install()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
  Write-Host "OK" -ForegroundColor Green
}

$endTime = Get-Date
Write-Host "Component successfully updated - Elapsed time : $(($endTime - $startTime).ToString('hh\:mm\:ss\.fff'))"
Write-Host ""

#WaitForKey

exit [int] [ErrorCode]::NO_ERROR
