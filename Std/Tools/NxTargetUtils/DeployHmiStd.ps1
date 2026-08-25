# ------------------------------------------------------------------------- #
#                                                                           #
#    Copyright (c) 2025 Robert Bosch Manufacturing Solutions GmbH           #
#    All rights reserved.                                                   #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Filename      :   DeployHmiStd.ps1                                     #
#    Project       :   Nexeed Automation Control plus                       #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Short description                                                      #
#    - Deploys HMI to target system                                         #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Moduleversions                                                         #
#    - V1.10  04.06.2025 - car2fe                                           #
#      remove all files only with $Remove flag                              #
#      preserve user configuration in RuntimeConfig folder                  #
#      added missing MQTT folder                                            #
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

# Register OCX in standard path
Function RegisterOcx([ProjectConfiguration] $PrjCfg)
{
  $startTime = Get-Date

  $par = @{RatClientScript = $PrjCfg.RatClientScript;  Hostname = $PrjCfg.Host.Hostname; TimeoutInSeconds = 20}

  $src = [FileConfiguration]::ResolvePlaceholderLocal($PrjCfg, "<StdPath>\Hmi_$($prjCfg.Deploy.HmiVersion)")
  $dst = [FileConfiguration]::ResolvePlaceholderLocal($PrjCfg, '<OpconAppPath>\HMI')
  
  # Get all ocx files in standard source directory
  [Array] $ocxFiles = Get-ChildItem -Path $($src + '\*') -Include *.ocx -Recurse
  foreach($ocx in $ocxFiles)
  {
    # Build full path for target system
    [string] $dstOcx = $dst + $ocx.FullName.Replace($src, '')

    $exitCode = -1
    $cmd = "cmd /c regsvr32 /s `"$dstOcx`""
    $err = RatRunProcess @par -Command $cmd -Privileged -ExitCode ([ref] $exitCode)
    if ($err -ne [ErrorCode]::NO_ERROR) { return $err }

    if ($exitCode -ne 0)
    { 
      WriteErrorMessage $($GLOBAL:RatErrorMessage -f $cmd, $exitCode)
      return [ErrorCode]::RAT_COMMAND_ERROR
    }
  }

  $endTime = Get-Date
  Write-Debug $($GLOBAL:DebugMessageET -f 'RegisterOcx', $exitCode, $($endTime - $startTime))

  return [ErrorCode]::NO_ERROR
}

# Get deploy flags (legacy)
[bool] $DeployStd    = [DeployConfiguration]::GetFlag('HmiStd')
[bool] $DeployCfg    = [DeployConfiguration]::GetFlag('HmiConfig')
[bool] $Deploy3dNav  = [DeployConfiguration]::GetFlag('Hmi3dNavigation')

# Get deploy flags (powershell)
[bool] $DeployIfRequired  = [DeployConfiguration]::GetFlag('HmiIfRequired')
[bool] $DeployForceUpdate = [DeployConfiguration]::GetFlag('HmiForceUpdate')

# Debug settings
#[bool] $DeployStd = $false
#[bool] $DeployCfg = $false
#[bool] $DeployIfRequired = $true
#[bool] $DeployForceUpdate = $false

#[bool] $Deploy3dNav = $true

# For compatibility with CpStudio versions < 5.3 :
# If the env var for 3DNavigation does not exist, use the HmiConfig env var to decide whether the 3DNavigation is deployed
$flag = Get-Childitem -Path 'Env:*' -Include "OCPENV_DEPLOY_Hmi3dNavigation"
if ($null -eq $flag)
{
  if ($DeployCfg) { $Deploy3dNav = $true }
}

# Check if we have anything to do
if ( (-not $DeployStd) -and (-not $DeployCfg) -and (-not $DeployIfRequired) -and (-not $DeployForceUpdate) -and (-not $Remove))
{
  exit [ErrorCode]::NO_ERROR
}

# Reset all deploy flags on remove
if ($Remove)
{
  $DeployStd = $DeployCfg = $DeployIfRequired = $DeployForceUpdate = $Deploy3dNav = $false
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
# OPC-UA pipe configuration (only for stopping)
# *************************************************************************
$pipe = [ProcessConfiguration]::new($prjCfg)
$pipe.Executable = '<OpconAppPath>\HMI\3DNavigation\VirtualAssist\VirtualAssist_Data\StreamingAssets\Pipe\PipeOpcuaComm.exe'

# *************************************************************************
# MQTT configuration (only for stopping)
# *************************************************************************
$mqtt = [ProcessConfiguration]::new($prjCfg)
$mqtt.Executable = '<OpconAppPath>\HMI\MQTT\mosquitto.Exe'

# *************************************************************************
# HMI configuration
# *************************************************************************
$hmi = [ProcessConfiguration]::new($prjCfg)
$hmi.Executable = '<OpconAppPath>\HMI\Opcon.HMI.Modulo.Exe'
$hmi.StopTimeoutInSeconds = 10
$hmi.ForceStopAfterTimeout = $true

# Startup batch 
$startupBatch = @('StartHmi.Bat')

# HMI standard files source
$hmiStdSrcFolder = "<StdPath>\Hmi_$($prjCfg.Deploy.HmiVersion)"

# Standard files that should not be copied to target system
$excludeStdFiles = @('*.xml', 'OpCon.HMI.Modulo.Shared.dll.config')

# Configuration files, excluded in std deploy, included in cfg deploy
$cfgFiles = @('Config.xml', 'OpCon.HMI.Modulo.vwn', 'OpCon.HMI.Modulo.*.lng', 'OpCon.HMI.Modulo.Gui.config', '*.dat', 'PlcHandler*.ini')

# Add standard files
$hmi.StdFiles += [FileConfiguration]::new(
  $prjCfg,                             # Project configuration
  $true,                               # Mirror flag          - robocopy parameter /mir : Mirrors a directory tree, deletes destination files and directories that no longer exist in the source
  $false,                              # Subdirectories flag  - robocopy parameter /s   : Copies subdirectories. This option automatically excludes empty directories.
  $false,                              # Empty flag           - robocopy parameter /e   : Copies subdirectories. This option automatically includes empty directories.
  $false,                              # CRC flag             - use CRC check instead of robocopy for comparison. Use for configuration files only, much slower than robocopy.
  $hmiStdSrcFolder,                    # Source directory (development system)
  '<OpconAppPath>\HMI',                # Destination directory (target system)
  @('*.*'),                            # File(s) to include
  $startupBatch + 
  $excludeStdFiles + 
  $cfgFiles,                           # File(s) to exclude

                                       # Directories to exclude
  @('Config', 'de',                    # Present in standard source, do not copy
    'Smartforms',                      # Copied with configuration, ignore it
    '3DNavigation',                    # Copied with configuration, ignore it
    'Alarms',                          # Keep it on target 
    'Log',                             # Keep it on target 
    'Logbook',                         # Keep it on target
    'RuntimeConfig')                   # Keep it on target (contains user database !!)
)                                  

# Apps folder (optional)
$stdApps = [FileConfiguration]::new(
  $prjCfg,                             # Project configuration
  $true,                               # Mirror flag          - robocopy parameter /mir : Mirrors a directory tree, deletes destination files and directories that no longer exist in the source
  $false,                              # Subdirectories flag  - robocopy parameter /s   : Copies subdirectories. This option automatically excludes empty directories.
  $true,                               # Empty flag           - robocopy parameter /e   : Copies subdirectories. This option automatically includes empty directories.
  $false,                              # CRC flag             - use CRC check instead of robocopy for comparison. Use for configuration files only, much slower than robocopy.
  "<ProjectPath>\Hmi\Apps",            # Source directory (development system)
  '<OpconAppPath>\HMI\Apps',           # Destination directory (target system)
  @('*.*'))                            # File(s) to include
$stdApps.Optional = $true
$hmi.StdFiles += $stdApps

# About folder (optional)
$stdAbout = [FileConfiguration]::new(
  $prjCfg,                             # Project configuration
  $true,                               # Mirror flag          - robocopy parameter /mir : Mirrors a directory tree, deletes destination files and directories that no longer exist in the source
  $false,                              # Subdirectories flag  - robocopy parameter /s   : Copies subdirectories. This option automatically excludes empty directories.
  $true,                               # Empty flag           - robocopy parameter /e   : Copies subdirectories. This option automatically includes empty directories.
  $false,                              # CRC flag             - use CRC check instead of robocopy for comparison. Use for configuration files only, much slower than robocopy.
  "<ProjectPath>\Hmi\About",           # Source directory (development system)
  '<OpconAppPath>\HMI\About',          # Destination directory (target system)
  @('*.*'))                            # File(s) to include
$stdAbout.Optional = $true
$hmi.StdFiles += $stdAbout

# Addons folder (optional)
$stdAddons = [FileConfiguration]::new(
  $prjCfg,                             # Project configuration
  $true,                               # Mirror flag          - robocopy parameter /mir : Mirrors a directory tree, deletes destination files and directories that no longer exist in the source
  $false,                              # Subdirectories flag  - robocopy parameter /s   : Copies subdirectories. This option automatically excludes empty directories.
  $true,                               # Empty flag           - robocopy parameter /e   : Copies subdirectories. This option automatically includes empty directories.
  $false,                              # CRC flag             - use CRC check instead of robocopy for comparison. Use for configuration files only, much slower than robocopy.
  "<ProjectPath>\Hmi\Addons",          # Source directory (development system)
  '<OpconAppPath>\HMI\Addons',         # Destination directory (target system)
  @('*.*'))                            # File(s) to include
$stdAddons.Optional = $true
$hmi.StdFiles += $stdAddons

# MQTT folder (optional)
$stdMqtt = [FileConfiguration]::new(
  $prjCfg,                             # Project configuration
  $true,                               # Mirror flag          - robocopy parameter /mir : Mirrors a directory tree, deletes destination files and directories that no longer exist in the source
  $false,                              # Subdirectories flag  - robocopy parameter /s   : Copies subdirectories. This option automatically excludes empty directories.
  $true,                               # Empty flag           - robocopy parameter /e   : Copies subdirectories. This option automatically includes empty directories.
  $false,                              # CRC flag             - use CRC check instead of robocopy for comparison. Use for configuration files only, much slower than robocopy.
  "$hmiStdSrcFolder\MQTT",             # Source directory (development system)
  '<OpconAppPath>\HMI\MQTT',           # Destination directory (target system)
  @('*.*'))                            # File(s) to include
$stdMqtt.Optional = $true
$hmi.StdFiles += $stdMqtt

# Add standard files (startup batch)
$hmi.StdFiles += [FileConfiguration]::new(
  $prjCfg,                             # Project configuration
  $false,                              # Mirror flag          - robocopy parameter /mir : Mirrors a directory tree, deletes destination files and directories that no longer exist in the source
  $false,                              # Subdirectories flag  - robocopy parameter /s   : Copies subdirectories. This option automatically excludes empty directories.
  $false,                              # Empty flag           - robocopy parameter /e   : Copies subdirectories. This option automatically includes empty directories.
  $false,                              # CRC flag             - use CRC check instead of robocopy for comparison. Use for configuration files only, much slower than robocopy.
  $hmiStdSrcFolder,                    # Source directory (development system)
  '<OpconAppPath>',                    # Destination directory (target system)
  @($startupBatch))                    # File(s) to include

# Add configuration files (root)
$hmi.CfgFiles += [FileConfiguration]::new(
  $prjCfg,                             # Project configuration
  $false,                              # Mirror flag          - robocopy parameter /mir : Mirrors a directory tree, deletes destination files and directories that no longer exist in the source
  $false,                              # Subdirectories flag  - robocopy parameter /s   : Copies subdirectories. This option automatically excludes empty directories.
  $false,                              # Empty flag           - robocopy parameter /e   : Copies subdirectories. This option automatically includes empty directories.
  $true,                               # CRC flag             - use CRC check instead of robocopy for comparison. Use for configuration files only, much slower than robocopy.
  '<ProjectPath>\Hmi',                 # Source directory (development system)
  '<OpconAppPath>\HMI',                # Destination directory (target system)
  $cfgFiles)                           # File(s) to include

# Add configuration files (smartforms)
$hmi.CfgFiles += [FileConfiguration]::new(
  $prjCfg,                             # Project configuration
  $true,                               # Mirror flag          - robocopy parameter /mir : Mirrors a directory tree, deletes destination files and directories that no longer exist in the source
  $false,                              # Subdirectories flag  - robocopy parameter /s   : Copies subdirectories. This option automatically excludes empty directories.
  $false,                              # Empty flag           - robocopy parameter /e   : Copies subdirectories. This option automatically includes empty directories.
  $true,                               # CRC flag             - use CRC check instead of robocopy for comparison. Use for configuration files only, much slower than robocopy.
  "<ProjectPath>\Hmi\Smartforms",      # Source directory (development system)
  '<OpconAppPath>\HMI\Smartforms',     # Destination directory (target system)
  @('*.*'))                            # File(s) to include

# 3D Navigation
$3dNav = [FileConfiguration]::new(
  $prjCfg,                             # Project configuration
  $true,                               # Mirror flag          - robocopy parameter /mir : Mirrors a directory tree, deletes destination files and directories that no longer exist in the source
  $false,                              # Subdirectories flag  - robocopy parameter /s   : Copies subdirectories. This option automatically excludes empty directories.
  $false,                              # Empty flag           - robocopy parameter /e   : Copies subdirectories. This option automatically includes empty directories.
  $false,                              # CRC flag             - use CRC check instead of robocopy for comparison. Use for configuration files only, much slower than robocopy.
  "<ProjectPath>\Hmi\3DNavigation",    # Source directory (development system)
  '<OpconAppPath>\HMI\3DNavigation',   # Destination directory (target system)
  @('*.*'))                            # File(s) to include
$3dNav.Optional = $true
if ( $DeployIfRequired -or $DeployForceUpdate )
{
  $hmi.CfgFiles += $3dNav
}
$startTime = Get-Date

# Check file configurations for paths without files
if (-not $Remove)
{
  # Check std file configurations for paths without files
  [ErrorCode] $err = $hmi.CheckEmptyStdPath()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }

  # Check cfg file configurations for paths without files
  [ErrorCode] $err = $hmi.CheckEmptyCfgPath()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
}

if (-not $Remove) {
  WriteMessage "Updating HMI"
} else {
  WriteMessage "Removing HMI"
  $DeployStd = $DeployCfg = $Deploy3dNav = $false
}

# Evaluate flags from powershell deployment
if ( $DeployIfRequired -or $DeployForceUpdate )
{
  Write-Host "Check if standard files need an update ... " -NoNewline
  $stdFilesNeedUpdate = $hmi.StdFilesNeedUpdate()
  if ($stdFilesNeedUpdate) { Write-Host "update required" } else { Write-Host "all files up to date" -ForegroundColor Green}

  Write-Host "Check if configuration files need an update ... " -NoNewline
  $cfgFilesNeedUpdate = $hmi.CfgFilesNeedUpdate()
  if ($cfgFilesNeedUpdate) { Write-Host "update required" } else { Write-Host "all files up to date" -ForegroundColor Green}

  Write-Host "Check if executable is running ... " -NoNewline
  $exeIsRunning = $hmi.IsRunning()
  if (-not $exeIsRunning) { Write-Host "executable is not running" } else { Write-Host "executable is running" -ForegroundColor Green}

  # Check if we have to do anything
  if ( (-not $stdFilesNeedUpdate) -and (-not $cfgFilesNeedUpdate) -and $exeIsRunning -and (-not $DeployForceUpdate) )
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
      $Deploy3dNav = $true
    }
    if (-not $exeIsRunning)  { $DeployStd = $true }
    if ($stdFilesNeedUpdate) { $DeployStd = $true }
    if ($cfgFilesNeedUpdate) { $DeployCfg = $true; $Deploy3dNav = $true }
  }
}

# ------------------------------------------------------------------------- #
# Stop HMI and subprocesses
# ------------------------------------------------------------------------- #
if ($DeployStd -or $DeployCfg -or $Deploy3dNav -or $Remove)
{
  # Save state of HMI for restart
  $hmiWasRunning = $hmi.IsRunning()

  Write-Host "Stopping HMI ... " -NoNewline
  [ErrorCode] $err = $hmi.Stop()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
  Write-Host "OK" -ForegroundColor Green

  Write-Host "Stopping MQTT ... " -NoNewline
  [ErrorCode] $err = $mqtt.Stop()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
  Write-Host "OK" -ForegroundColor Green

  Write-Host "Stopping OPC-UA pipe ... " -NoNewline
  [ErrorCode] $err = $pipe.Stop()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
  Write-Host "OK" -ForegroundColor Green
}

# ------------------------------------------------------------------------- #
# Remove files
# ------------------------------------------------------------------------- #
if ($Remove)
{
  Write-Host "Removing files ... " -NoNewline
  $std = $hmi.StdFiles[0].DstPath
  if (Test-Path -Path $std) { Remove-Item -Path $std -Recurse -Force }
  Write-Host "OK" -ForegroundColor Green

  Write-Host "Removing startup batch ... " -NoNewline
  $batch = [FileConfiguration]::ResolvePlaceholderRemote($prjCfg, "<OpconAppPath>\$startupBatch")
  if (Test-Path -Path $batch) { Remove-Item -Path $batch -Force }
  Write-Host "OK" -ForegroundColor Green
}

# ------------------------------------------------------------------------- #
# Deploy standard files
# ------------------------------------------------------------------------- #
if ($DeployStd)
{
  Write-Host "Deploying standard files ... " -NoNewline
  [ErrorCode] $err = $hmi.CopyStdFiles()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
  Write-Host "OK" -ForegroundColor Green

  Write-Host "Register OCX ... " -NoNewline
  [ErrorCode] $err = RegisterOcx($prjCfg)
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
  Write-Host "OK" -ForegroundColor Green
}

# ------------------------------------------------------------------------- #
# Deploy configuration files
# ------------------------------------------------------------------------- #
if ($DeployCfg)
{
  Write-Host "Deploying configuration files ... " -NoNewline
  [ErrorCode] $err = $hmi.CopyCfgFiles()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
  Write-Host "OK" -ForegroundColor Green
}

# ------------------------------------------------------------------------- #
# Deploy 3D navigation files
# ------------------------------------------------------------------------- #
if ($Deploy3dNav)
{
  # Remove 3D navigation folder on target if 3D navigation folder is not in project folder
  if (-not (Test-Path -Path $3dNav.SrcPath) -and (Test-Path -Path $3dNav.DstPath) )
  {
    Write-Host "Removing 3D Navigation from target ... " -NoNewline
    Remove-Item -Path $3dNav.DstPath -Recurse -Force
    Write-Host "OK" -ForegroundColor Green
  }
  else
  {
    Write-Host "Updating 3D Navigation ... " -NoNewline
    [ErrorCode] $err = CopyFilesToTarget -Files $3dNav
    if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
    Write-Host "OK" -ForegroundColor Green
  }
}

# ------------------------------------------------------------------------- #
# Restart HMI
# ------------------------------------------------------------------------- #
if ($hmiWasRunning -and (-not $Remove))
{
  $exeIsRunning = $hmi.IsRunning()
  if (-not $exeIsRunning)
  {
    Write-Host "Starting HMI ... " -NoNewline
    [ErrorCode] $err = $hmi.ExecuteFile("<OpconAppPath>\$startupBatch")
    if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
    Write-Host "OK" -ForegroundColor Green
  }
}

$endTime = Get-Date
Write-Host "Component successfully updated - Elapsed time : $(($endTime - $startTime).ToString('hh\:mm\:ss\.fff'))"
Write-Host ""

exit [int] [ErrorCode]::NO_ERROR
