# ------------------------------------------------------------------------- #
#                                                                           #
#    Copyright (c) 2025 Robert Bosch Manufacturing Solutions GmbH           #
#    All rights reserved.                                                   #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Filename      :   DeployLicServerStd.ps1                               #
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

# Local license server needs special handling for install / uninstall
class LicServerConfiguration : ServiceConfiguration
{
  # Constructor
  LicServerConfiguration([ProjectConfiguration] $prjCfg)
  {
    $this._init($prjCfg)
  }

  # Install the service
  [ErrorCode] Install()
  {
    # Resolve placeholders
    $this._resolvePlaceholders()

    # Check if executable exists
    if (-not (Test-Path -Path $this._remoteExecutable))
    {
      Write-Error "The service executable '$($this._remoteExecutable)' is missing."
      return [ErrorCode]::FILE_NOT_FOUND
    }

    $par = @{RatClientScript = $this._prjCfg.RatClientScript;  Hostname = $this._prjCfg.Host.Hostname}
    $to  = @{TimeoutInSeconds = $this._prjCfg.Deploy.ServiceTimeout}
  
    # Check write filter
    [bool] $wfActive = $false
    [ErrorCode] $err = CheckIfWriteFilterIsActive @par -IsActive ([ref] $wfActive)
    if ($err -ne [ErrorCode]::NO_ERROR) { return $err}
    if ($wfActive)
    {
      WriteErrorMessage "Service cannot be installed because write filter is enabled"
      return [ErrorCode]::WRITE_FILTER_ENABLED
    }

    # Register eventlog
    $exitCode = -1
    $startTime = Get-Date

    $cmd = "cmd /c `"$($this._localExecutable)`" -registersyslog"
    [ErrorCode] $err = RatRunProcess @par @to -Command $cmd -Privileged -ExitCode ([ref] $exitCode)
    if ($err -ne [ErrorCode]::NO_ERROR) { return $err }
    
    $endTime = Get-Date
    Write-Debug $($GLOBAL:DebugMessageET -f 'RegisterEventLog', $exitCode, $($endTime - $startTime))

    if ($exitCode -ne 0)
    { 
      WriteErrorMessage $($GLOBAL:RatErrorMessage -f $cmd, $exitCode)
      $this.LastError = [ErrorCode]::RAT_COMMAND_ERROR
      return $this.LastError
    }

    # Register service
    $exitCode = -1
    $startTime = Get-Date

    $cmd = "cmd /c `"$($this._localExecutable)`" -registerservice"
    [ErrorCode] $err = RatRunProcess @par @to -Command $cmd -Privileged -ExitCode ([ref] $exitCode)
    if ($err -ne [ErrorCode]::NO_ERROR) { return $err }
    
    $endTime = Get-Date
    Write-Debug $($GLOBAL:DebugMessageET -f 'RegisterService', $exitCode, $($endTime - $startTime))

    if ($exitCode -ne 0)
    { 
      WriteErrorMessage $($GLOBAL:RatErrorMessage -f $cmd, $exitCode)
      $this.LastError = [ErrorCode]::RAT_COMMAND_ERROR
      return $this.LastError
    }

    # Start the service
    [ErrorCode] $err = $this.Start()
    if ($err -ne [ErrorCode]::NO_ERROR) { return $err }

    return [ErrorCode]::NO_ERROR
  }

  # Uninstall the service
  [ErrorCode] Uninstall()
  {
    # Check if the service is installed
    if (-not $this.IsInstalled()) { return $this.LastError }

    # Resolve placeholders
    $this._resolvePlaceholders()

    $par = @{RatClientScript = $this._prjCfg.RatClientScript;  Hostname = $this._prjCfg.Host.Hostname}
    $to  = @{TimeoutInSeconds = $this._prjCfg.Deploy.ServiceTimeout}
  
    # Check write filter
    [bool] $wfActive = $false
    [ErrorCode] $err = CheckIfWriteFilterIsActive @par -IsActive ([ref] $wfActive)
    if ($err -ne [ErrorCode]::NO_ERROR) { return $err}
    if ($wfActive)
    {
      WriteErrorMessage "Service cannot be uninstalled because write filter is enabled"
      return [ErrorCode]::WRITE_FILTER_ENABLED
    }

    # Stop the service
    [ErrorCode] $err = $this.Stop()
    if ($err -ne [ErrorCode]::NO_ERROR) { return $err }

    # Check if executable exists
    if (-not (Test-Path -Path $this._remoteExecutable))
    {
      # File does not exist -> nothing to uninstall  
      return [ErrorCode]::NO_ERROR
    }
    
    # Unregister eventlog
    $exitCode = -1
    $startTime = Get-Date

    $cmd = "cmd /c `"$($this._localExecutable)`" -unregistersyslog"
    [ErrorCode] $err = RatRunProcess @par @to -Command $cmd -Privileged -ExitCode ([ref] $exitCode)
    if ($err -ne [ErrorCode]::NO_ERROR) { return $err }

    $endTime = Get-Date
    Write-Debug $($GLOBAL:DebugMessageET -f 'UnregisterEventLog', $exitCode, $($endTime - $startTime))

    if ($exitCode -ne 0)
    { 
      WriteErrorMessage $($GLOBAL:RatErrorMessage -f $cmd, $exitCode)
      $this.LastError = [ErrorCode]::RAT_COMMAND_ERROR
      return $this.LastError
    }

    # Unregister service
    $exitCode = -1
    $startTime = Get-Date

    $cmd = "cmd /c `"$($this._localExecutable)`" -unregisterservice"
    [ErrorCode] $err = RatRunProcess @par  @to -Command $cmd -Privileged -ExitCode ([ref] $exitCode)
    if ($err -ne [ErrorCode]::NO_ERROR) { return $err }
    
    $endTime = Get-Date
    Write-Debug $($GLOBAL:DebugMessageET -f 'UnregisterService', $exitCode, $($endTime - $startTime))

    if ($exitCode -ne 0)
    { 
      WriteErrorMessage $($GLOBAL:RatErrorMessage -f $cmd, $exitCode)
      $this.LastError = [ErrorCode]::RAT_COMMAND_ERROR
      return $this.LastError
    }

    return [ErrorCode]::NO_ERROR
  }
}

# Get deploy flags (legacy)
[bool] $DeployStd = [DeployConfiguration]::GetFlag('LicServerStd')
[bool] $DeployCfg = $DeployStd #[DeployConfiguration]::GetFlag('LicServerConfig') # not needed with license server

# Get deploy flags (powershell)
[bool] $DeployIfRequired  = [DeployConfiguration]::GetFlag('LicServerIfRequired')
[bool] $DeployForceUpdate = [DeployConfiguration]::GetFlag('LicServerForceUpdate')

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
# License Server configuration
# *************************************************************************
$lls = [LicServerConfiguration]::new($prjCfg)
$lls.Name            = 'Bosch.Nexeed.Automation.LocalLicense.Server'
$lls.Executable      = '<OpconAppPath>\LLS\Bosch.Nexeed.Automation.LocalLicense.Server64.exe'

# Add standard files
$lls.StdFiles += [FileConfiguration]::new(
  $prjCfg,               # Project configuration
  $true,                 # Mirror flag          - robocopy parameter /mir : Mirrors a directory tree, deletes destination files and directories that no longer exist in the source
  $false,                # Subdirectories flag  - robocopy parameter /s   : Copies subdirectories. This option automatically excludes empty directories.
  $false,                # Empty flag           - robocopy parameter /e   : Copies subdirectories. This option automatically includes empty directories.
  $false,                # CRC flag             - use CRC check instead of robocopy for comparison. Use for configuration files only, much slower than robocopy.
  '<StdPath>\LicServer', # source directory (development system)
  '<OpconAppPath>\LLS',  # Destination directory (target system)
  @('*.*'),              # File(s) to include
  @('*32.exe'))          # File(s) to exclude

$startTime = Get-Date

# Check file configurations for paths without files
if (-not $Remove)
{
  # Check std file configurations for paths without files
  [ErrorCode] $err = $lls.CheckEmptyStdPath()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }

  # Check cfg file configurations for paths without files
  [ErrorCode] $err = $lls.CheckEmptyCfgPath()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
}

if (-not $Remove) {
  WriteMessage "Updating LicenseServer"
} else {
  WriteMessage "Removing LicenseServer"
}

# Evaluate flags from powershell deployment
if ( $DeployIfRequired -or $DeployForceUpdate )
{
  Write-Host "Check if standard files need an update ... " -NoNewline
  $stdFilesNeedUpdate = $lls.StdFilesNeedUpdate()
  if ($stdFilesNeedUpdate) { Write-Host "update required" } else { Write-Host "all files up to date" -ForegroundColor Green}

  #Write-Host "Check if configuration files need an update ... " -NoNewline
  $cfgFilesNeedUpdate = $false #$lls.CfgFilesNeedUpdate()
  #if ($cfgFilesNeedUpdate) { Write-Host "update required" } else { Write-Host "all files up to date" -ForegroundColor Green}

  Write-Host "Check if service is running ... " -NoNewline
  $serviceIsRunning = $lls.IsRunning()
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
      #$DeployCfg = $true
    }
    if (-not $serviceIsRunning) { $DeployStd = $true }
    if ($stdFilesNeedUpdate)    { $DeployStd = $true }
    #if ($cfgFilesNeedUpdate)    { $DeployCfg = $true }
  }
}

# ------------------------------------------------------------------------- #
# Uninstall service
# ------------------------------------------------------------------------- #
if ($DeployStd -or $Remove)
{
  Write-Host "Uninstalling service ... " -NoNewline
  [ErrorCode] $err = $lls.Uninstall()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
  Write-Host "OK" -ForegroundColor Green
}

# ------------------------------------------------------------------------- #
# Remove files
# ------------------------------------------------------------------------- #
if ($Remove)
{
  Write-Host "Removing files ... " -NoNewline
  $std = $lls.StdFiles[0].DstPath
  if (Test-Path -Path $std) { Remove-Item -Path $std -Recurse -Force }
  Write-Host "OK" -ForegroundColor Green
}

# ------------------------------------------------------------------------- #
# Deploy standard files
# ------------------------------------------------------------------------- #
if ($DeployStd)
{
  Write-Host "Deploying standard files ... " -NoNewline
  [ErrorCode] $err = $lls.CopyStdFiles()
  if ($err -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
  Write-Host "OK" -ForegroundColor Green
}

# ------------------------------------------------------------------------- #
# Install service
# ------------------------------------------------------------------------- #
if ($DeployStd)
{
  Write-Host "Installing service ... " -NoNewline
  [ErrorCode] $ret = $lls.Install()
  if ($ret -ne [ErrorCode]::NO_ERROR) { exit [int] $err }
  Write-Host "OK" -ForegroundColor Green
}

$endTime = Get-Date
Write-Host "Component successfully updated - Elapsed time : $(($endTime - $startTime).ToString('hh\:mm\:ss\.fff'))"
Write-Host ""

#WaitForKey

exit [int] [ErrorCode]::NO_ERROR
