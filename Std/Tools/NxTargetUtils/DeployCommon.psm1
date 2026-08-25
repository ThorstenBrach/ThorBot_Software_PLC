# ------------------------------------------------------------------------- #
#                                                                           #
#    Copyright (c) 2024 Robert Bosch Manufacturing Solutions GmbH           #
#    All rights reserved.                                                   #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Filename      :   DeployCommon.ps1                                     #
#    Project       :   Nexeed Automation Control plus                       #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Short description                                                      #
#    - Common used declarations for deploying to target system              #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Moduleversions                                                         #
#    - V1.20  06.05.2025 - car2fe & tah7sio                                 #
#      skip validation if CXA                                               #
#    - V1.10  20.03.2025 - car2fe                                           #
#      removed check of PlcType (does not exist in CPS version < 5.8)       #
#    - V1.00  16.12.2024 - car2fe                                           #
#      initial version                                                      #
#                                                                           #
# ------------------------------------------------------------------------- #

# ------------------------------------------------------------------------- #
# Error codes 
# ------------------------------------------------------------------------- #
Enum ErrorCode
{
  # No error, success
  NO_ERROR = 0

  # Project configuration is invalid
  PRJCFG_INVALID = 30001

  # File not found
  FILE_NOT_FOUND = 30002

  # Robocopy executable not found
  ROBOCOPY_NOT_FOUND = 30003

  # Robocopy copy error
  ROBOCOPY_COPY_ERROR = 30004

  # Source directory not found
  SRCDIR_NOT_FOUND = 30005

  # RAT client  error
  RAT_CLIENT_ERROR = 30006

  # RAT command error
  RAT_COMMAND_ERROR = 30007

  # Write filter is enabled
  WRITE_FILTER_ENABLED = 30008

  # Service did not start
  SERVICE_NOT_STARTED = 30009

  # Service did not stop
  SERVICE_NOT_STOPPED = 30010

  # Service is not installed
  SERVICE_NOT_INSTALLED = 30011

  # Process did not stop
  PROCESS_NOT_STARTED = 30012

  # Process did not stop
  PROCESS_NOT_STOPPED = 30013
}

# ------------------------------------------------------------------------- #
# Constants (defined globally for access from any powershell script innvocation)
# ------------------------------------------------------------------------- #
$Headline = "*******************************************************************************"

# Error message for RAT command with exit code <> 0
[string] $GLOBAL:RatErrorMessage = "RAT client command error.`nThe command '{0}' returned exit code {1}/0x{1:x}"

# Debug message elapsed time.
[string] $GLOBAL:DebugMessageET  = "{0,-30} - ExitCode : {1, -3} ET : {2}'"

# Error message for empty configuration/standard path.
[string] $GLOBAL:PathEmptyMessage = "The path`n" +
                                    "`"{0}`"`n" +
                                    "on the development system is not present or does not contain the required files ({1}).`n" +
                                    "{2}"
# Hint for empty configuration path.
[string] $GLOBAL:CfgPathEmptyHint = "?? Control plus Studio Export/Configuration missing ??"

# Hint for empty standard path.
[string] $GLOBAL:StdPathEmptyHint = "?? Manually deleted or renamed ??"
                                       
# The default timeout in seconds for executing the command.
[uint32] $GLOBAL:DefaultCommandTimeoutRat = 20

# The default timeout for establishing the connection in seconds.
[uint32] $GLOBAL:DefaultConnectTimeoutRat = 90

# ------------------------------------------------------------------------- #
# Copy a directory with RoboCopy
# ------------------------------------------------------------------------- #
Function CopyDirectory
(
  # The source directory
  [Parameter(Mandatory=$true)]
  [string] $SrcDir,

  # The destination directory
  [Parameter(Mandatory=$true)]
  [string] $DstDir,

  # The files to include (wildcards are allowed)
  [Parameter(Mandatory=$true)]
  [string[]] $IncludeFile,

  # Flag if one or more files were copied
  [Parameter(Mandatory=$true)]
  [ref] $FilesCopied,

  # The files to exclude (wildcards are allowed)
  [string[]] $ExcludeFile,

  # The directories to exclude (wildcards are allowed)
  [string[]] $ExcludeDir,
  
  # Additional robocopy flags
  [string[]] $AdditionalFlags,

  # Mirror directory tree
  [switch] $MIR,

  # Copies subdirectories. This option automatically excludes empty directories.
  [switch] $S,

  # Copies subdirectories. This option automatically includes empty directories.
  [switch] $E,

  # Check only (without copying)
  [switch] $CheckOnly
)
{
  # robocopy parameters
  # /R   - Number of Retries on failed copies
  # /W   - Wait time between retries
  # /DST - Compensate for one-hour DST time differences
  # /FFT - Assume FAT File Times (2-second date/time granularity)
  # /NP  - No Progress - don't display % copied
  # /NDL - No Directory List - don't log directory names
  # /NFL - No File List - don't log file names
  # /NJH - No Job Header
  # /NJS - No Job Summary
  [string[]] $roboParams = @('/r:5',  '/w:5',  '/dst',  '/fft',  '/np',  '/ndl',  '/nfl', '/njh',  '/njs')

  # Get path to robocopy.exe
  $rc = Get-Command Robocopy.exe -ErrorAction SilentlyContinue
  if ($null -eq $rc)
  {
    Write-Host $Headline                                       -ForegroundColor Red
    Write-Host "Cannot find robocopy executable."              -ForegroundColor Red
    Write-Host "Ensure that robocopy is installed and "        -ForegroundColor Red
    Write-Host "included in the path environment variable."    -ForegroundColor Red
    Write-Host $Headline                                       -ForegroundColor Red
    return [ErrorCode]::ROBOCOPY_NOT_FOUND
  }

  # Check source directory
  if (-not (Test-Path -Path $SrcDir -PathType Container))
  {
    Write-Host $Headline                                       -ForegroundColor Red
    Write-Host "Cannot find the source directory to copy."     -ForegroundColor Red
    Write-Host "'$SrcDir'"                                     -ForegroundColor Red
    Write-Host $Headline                                       -ForegroundColor Red
    return [ErrorCode]::SRCDIR_NOT_FOUND
  }

  # Create destination directory
  if ( (-not (Test-Path -Path $DstDir -PathType Container)) -and (-not $CheckOnly) )
  {
    $null = New-Item -ItemType Container -Path $DstDir -Force
  }

  # Build command line
  $CmdLine = $IncludeFile + $roboParams

  # Add excluded files to command line
  if ($null -ne $ExcludeFile)
  {
    foreach ($ex in $ExcludeFile)
    {
      $CmdLine += '/xf'
      $CmdLine += "$ex"
    }
  }

  # Add excluded directories to command line
  if ($null -ne $ExcludeDir)
  {
    foreach ($ex in $ExcludeDir)
    {
      $CmdLine += '/xd'
      $CmdLine += "$($ex.TrimEnd('\'))"
    }
  }

  # Add additional flags to command line
  if ($null -ne $AdditionalFlags)
  {
    foreach ($flag in $AdditionalFlags)
    {
      $CmdLine += $flag
    }
  }
  
  # Add switches to command line
  if ($MIR.IsPresent)       { $CmdLine += '/mir' }
  if ($S.IsPresent)         { $CmdLine += '/s'   }
  if ($E.IsPresent)         { $CmdLine += '/e'   }
  if ($CheckOnly.IsPresent) { $CmdLine += '/l'   }

  # Prepare source directory (without trailing backslashes, weird behaviour)
  $src = "$($SrcDir.TrimEnd('\'))"
  # Prepare destination directory (without trailing backslashes, weird behaviour)
  $dst = "$($DstDir.TrimEnd('\'))"

  # Run the copy command
  # Redirect output to host for displaying errors
  Write-Verbose "robocopy $src $dst $CmdLine"
  &robocopy $src $dst $CmdLine | ForEach-Object -Process { 
    # Filter out empty strings and extra files (disturbs clean console output)
    if (-not [string]::IsNullOrEmpty($_) -and -not $_.Contains('*EXTRA'))
    {
      $_
    } 
  } | Out-Host

  if ($LastExitCode -ge 8)
  {
    # Any value greater than 8 indicates that there was at least one failure during the copy operation.
    $hex = "0x{0:x}" -f $LastExitCode
    Write-Host $Headline                                       -ForegroundColor Red
    Write-Host "Error copying directory ($LastExitCode $hex)." -ForegroundColor Red
    Write-Host "Source      : $src"                            -ForegroundColor Red
    Write-Host "Destination : $dst"                            -ForegroundColor Red
    Write-Host $Headline                                       -ForegroundColor Red
    return [ErrorCode]::ROBOCOPY_COPY_ERROR
  }
  
  # Update copied flag
  # 0 - No files were copied. No failure was encountered. No files were mismatched. The files already exist in the destination directory; therefore, the copy operation was skipped.
  # 2 - There are some additional files in the destination directory that are not present in the source directory. No files were copied.
  # 6 -	Additional files and mismatched files exist. No files were copied and no failures were encountered. This means that the files already exist in the destination directory.
  if (($LastExitCode -eq 0) -or ($LastExitCode -eq 2) -or ($LastExitCode -eq 6))
  {
    $FilesCopied.Value = $false 
  }
  else
  {
    $FilesCopied.Value = $true 
  }

  return [ErrorCode]::NO_ERROR
}

# ------------------------------------------------------------------------- #
# Check path for file configuration without files
# ------------------------------------------------------------------------- #
Function CheckEmptyPath()
{
  param(

    # File configuration
    [parameter(Mandatory=$true)]
    [FileConfiguration[]] $Files,

    [parameter(Mandatory=$true)]
    [string] $Hint
  )

  foreach ($fileCfg in $Files)
  {
    Write-Verbose "GetEmptyPath - SrcPath : $($fileCfg.SrcPath)"
    Write-Verbose "GetEmptyPath - Include : $($fileCfg.IncludeFile)"
    Write-Verbose "GetEmptyPath - Exclude : $($fileCfg.ExcludeFile)"

    $srcFiles = Get-ChildItem -Path $($fileCfg.SrcPath + '\*') -Include $fileCfg.IncludeFile -Exclude $fileCfg.ExcludeFile -Recurse
    if ($null -eq $srcFiles) 
    {
      if (-not $fileCfg.Optional)
      {
        WriteErrorMessage $($GLOBAL:PathEmptyMessage -f $fileCfg.SrcPath, $($fileCfg.IncludeFile -join ','), $Hint)
        return [ErrorCode]::FILE_NOT_FOUND
      }
    }
  }
  return [ErrorCode]::NO_ERROR
}

# ------------------------------------------------------------------------- #
# Check if files have to be updated
# Returns $true if files have to be updated
# ------------------------------------------------------------------------- #
Function CheckFilesForUpdate()
{
  param(

    # File configuration
    [parameter(Mandatory=$true)]
    [FileConfiguration[]] $Files
  )
  
  foreach ($fileCfg in $Files)
  {
    # Skip compare if optional flag is set and source directory does not exist
    if ($fileCfg.Optional -and -not (Test-Path -Path $fileCfg.SrcPath)) { Continue }

    if ($fileCfg.CRC)
    {
      Write-Verbose "CheckFilesForUpdate - SrcPath : $($fileCfg.SrcPath)"
      Write-Verbose "CheckFilesForUpdate - Include : $($fileCfg.IncludeFile)"
      Write-Verbose "CheckFilesForUpdate - Exclude : $($fileCfg.ExcludeFile)"

      # Get all files in source and destination 
      [Array] $srcFiles = Get-ChildItem -Path $($fileCfg.SrcPath + '\*') -Include $fileCfg.IncludeFile -Exclude $fileCfg.ExcludeFile -Recurse
      [Array] $dstFiles = Get-ChildItem -Path $($fileCfg.DstPath + '\*') -Include $fileCfg.IncludeFile -Exclude $fileCfg.ExcludeFile -Recurse

      # Check if anything is present on target
      if ($dstFiles.Length -eq 0)
      {
        # File not found on target -> we have to update it
        return $true
      }

      foreach ($srcFile in $srcFiles)
      {
        # Build relative path of source files
        [string] $relPath = $srcFile.FullName.Replace($fileCfg.SrcPath, '')
        # Find the file in destination with the same relative path
        $dstFile = $dstFiles | Where-Object { $($_.FullName.Replace($fileCfg.DstPath, '')) -eq $relPath }
        if ($null -eq $dstFile)
        {
          # File not found on target -> we have to update it
          return $true
        }

        # Create checksums
        $srcChecksum = Get-FileHash -Path $srcFile
        $dstChecksum = Get-FileHash -Path $dstFile
        if ($srcChecksum.Hash -ne $dstChecksum.Hash)
        {
          Write-Verbose "CRC different : $srcFile"
          # Checksum different -> we have to update it
          return $true
        }
      }
    }
    else
    {
      $filesCopied = $false
      $null = CopyDirectory -SrcDir $fileCfg.SrcPath -DstDir $fileCfg.DstPath -IncludeFile $fileCfg.IncludeFile -ExcludeFile $fileCfg.ExcludeFile -ExcludeDir $fileCfg.ExcludeDir -FilesCopied ([ref] $filesCopied) -CheckOnly -MIR:$($fileCfg.MIR) -S:$($fileCfg.S) -E:$($fileCfg.E) -AdditionalFlags $fileCfg.AdditionalFlags
      
      if ($filesCopied)
      {
        return $true
      }
    }
  }
  return $false
}

# ------------------------------------------------------------------------- #
# Copy files to target system (with robocopy)
# ------------------------------------------------------------------------- #
Function CopyFilesToTarget()
{
  param(
    # File configuration
    [parameter(Mandatory=$true)]
    [FileConfiguration[]] $Files
  )

  $startTime = Get-Date
  foreach ($fileCfg in $Files)
  {
    # Skip copy if optional flag is set and source directory does not exist
    if ($fileCfg.Optional -and -not (Test-Path -Path $fileCfg.SrcPath)) { Continue }

    $filesCopied = $false
    [ErrorCode] $err = CopyDirectory -SrcDir $fileCfg.SrcPath -DstDir $fileCfg.DstPath -IncludeFile $fileCfg.IncludeFile -ExcludeFile $fileCfg.ExcludeFile -ExcludeDir $fileCfg.ExcludeDir -FilesCopied ([ref] $filesCopied) -MIR:$($fileCfg.MIR) -S:$($fileCfg.S) -E:$($fileCfg.E) -AdditionalFlags $fileCfg.AdditionalFlags
    if ($err -ge 8) { return $err }
  }
  $endTime = Get-Date
  Write-Debug $($GLOBAL:DebugMessageET -f 'CopyFilesToTarget', [int] $err, $($endTime - $startTime))
  return [ErrorCode]::NO_ERROR
}

#region Configuration Classes

# ------------------------------------------------------------------------- #
# Maps the contents of the nxhc file
# ------------------------------------------------------------------------- #
class HostConfiguration
{
  hidden [string] $_myName

  # The hostname
  [string] $Hostname

  # The user name
  [string] $Username

  # The password
  [string] $Password

    # The port
  [string] $Port

  # The filename for the configuration
  [string] $Filename

  # Constructor
  HostConfiguration()
  {
    $this._myName = $this.ToString()

    $this.Hostname = $env:OCPENV_CONNECT_Hostname
    $this.Username = $env:OCPENV_CONNECT_Username
    $this.Password = $env:OCPENV_CONNECT_Password
    $this.Port     = $env:OCPENV_CONNECT_Port
    $this.Filename = "$($env:OCPENV_CONNECT_BaseDir)$($env:OCPENV_CONNECT_Filename).nxhc"
  }

  # Check if configuration is valid
  [bool] IsValid()
  {
    if ([string]::IsNullOrEmpty($this.Hostname)) { Write-Host "$($this._myName).Hostname is not set !!" -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.Username)) { Write-Host "$($this._myName).Username is not set !!" -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.Password)) { Write-Host "$($this._myName).Password is not set !!" -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.Filename)) { Write-Host "$($this._myName).Filename is not set !!" -ForegroundColor Red; return $false }

    if (-not $(Test-Path ($this.Filename))) { Write-Host "$($this._myName).Filename '$($this.Filename)' does not exist !!" -ForegroundColor Red; return $false }

    return $true
  }

  # Dump values
  Dump()
  {
    Write-Verbose $SCRIPT:Headline
    Write-Verbose $($this._myName)
    Write-Verbose "Hostname : '$($this.Hostname)'"
    Write-Verbose "Username : '$($this.Username)'"
    Write-Verbose "Password : '$($this.Password)'"
    Write-Verbose "Port     : '$($this.Port)'"
    Write-Verbose "Filename : '$($this.Filename)'"
    Write-Verbose $SCRIPT:Headline
    Write-Verbose ""
  }
}

# ------------------------------------------------------------------------- #
# Maps the contents of the nxdc file
# ------------------------------------------------------------------------- #
class DeployConfiguration
{
  hidden [string] $_myName

  # The application name for the certificate (e.g. "ControlPlusStudio(RAT)")
  [string] $CertAppName

  # The HMI version (e.g. "V5_8")
  [string] $HmiVersion

  # Flag target is a PLC
  [bool] $IsPlc

  # The PLC type (e.g. "BTC")
  [string] $PlcType

  # The service timeout in s (e.g. 120)
  [int] $ServiceTimeout

  # The timeout for stopping an interactive service in s (e.g. 60)
  [int] $StopProcessTimeout

  # The filename for the configuration
  [string] $Filename

  # Constructor
  DeployConfiguration()
  {
    $this._myName = $this.ToString()

    $this.CertAppName        = $env:OCPENV_DEPLOY_CERTAPPNAME
    $this.IsPlc              = ($env:OCPENV_DEPLOY_IsPlc -eq $True)
    $this.PlcType            = $env:OCPENV_DEPLOY_PlcType
    $this.ServiceTimeout     = $env:OCPENV_DEPLOY_SERVICE_TIMEOUT
    $this.StopProcessTimeout = $env:OCPENV_DEPLOY_STOPPROCESS_TIMEOUT
    $this.Filename           = "$($env:OCPENV_DEPLOY_BaseDir)$($env:OCPENV_DEPLOY_Filename).nxdc"
    $this.HmiVersion         = $env:OCPENV_DEPLOY_HmiVersion
    # set default if missing
    if ([string]::IsNullOrEmpty($this.HmiVersion)) { $this.HmiVersion = 'V5_0'}
    if ([string]::IsNullOrEmpty($this.PlcType)) { $this.PlcType = ''}
  }

  # Check if configuration is valid
  [bool] IsValid()
  {
    if ([string]::IsNullOrEmpty($this.CertAppName)) { Write-Host "$($this._myName).CertAppName is not set !!"        -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.HmiVersion )) { Write-Host "$($this._myName).HmiVersion is not set !!"         -ForegroundColor Red; return $false }
#    if ([string]::IsNullOrEmpty($this.PlcType    )) { Write-Host "$($this._myName).PlcType is not set !!"            -ForegroundColor Red; return $false }
    if ($this.ServiceTimeout -eq 0)                 { Write-Host "$($this._myName).ServiceTimeout is not set !!"     -ForegroundColor Red; return $false }
    if ($this.StopProcessTimeout -eq 0)             { Write-Host "$($this._myName).StopProcessTimeout is not set !!" -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.Filename))    { Write-Host "$($this._myName).Filename is not set !!"           -ForegroundColor Red; return $false }

    if (-not $(Test-Path ($this.Filename))) { Write-Host "$($this._myName).Filename '$($this.Filename)' does not exist !!" -ForegroundColor Red; return $false }

    return $true
  }

  static [bool] GetFlag([string] $Entry)
  {
    $flag = Get-Childitem -Path 'Env:*' -Include "OCPENV_DEPLOY_$Entry"
    if ( ($null -ne $flag) -and ($flag.Value -eq 'True') )
    {
      return $true
    }
    return $false
  }

  # Dump values
  Dump()
  {
    Write-Verbose $SCRIPT:Headline
    Write-Verbose $($this._myName)
    Write-Verbose "CertAppName        : '$($this.CertAppName)'"
    Write-Verbose "HmiVersion         : '$($this.HmiVersion)'"
    Write-Verbose "IsPlc              : '$($this.IsPlc)'"
    Write-Verbose "PlcType            : '$($this.PlcType)'"
    Write-Verbose "ServiceTimeout     : '$($this.ServiceTimeout)'"
    Write-Verbose "StopProcessTimeout : '$($this.StopProcessTimeout)'"
    Write-Verbose "Filename           : '$($this.Filename)'"
    Write-Verbose $SCRIPT:Headline
    Write-Verbose ""
  }
}

# ------------------------------------------------------------------------- #
# Maps the target settings
# ------------------------------------------------------------------------- #
class TargetConfiguration
{
  hidden [string] $_myName

  # The administrator account (e.g. "NexeedAdmin")
  [string] $AdminAccount

  # The user account (e.g. "NexeedUser")
  [string] $UserAccount

  # The label of the boot drive (e.g. "OPCONBOOT")
  [string] $BootLabel

  # The label of the data drive (e.g. "OPCONDATA")
  [string] $DataLabel

  # The label of the service stick (e.g. "OpConPE")
  [string] $ServiceLabel

  # The application path (e.g. "C:\OpconApp")
  [string] $AppPath

  # The data path (e.g. "D:\OpconData")
  [string] $DataPath

  # The system path (e.g. "C:\windows\Opcon")
  [string] $SysPath
  
  # The certificate path (e.g. "C:\NexeedLocal")
  [string] $CertPath

  # The licenses path (e.g. "C:\NexeedLocal")
  [string] $LicPath

  # The target mode (e.g. "PLC", "HMI")
  [string] $Mode

  # The control type (e.g. "VPB40.4")
  [string] $ControlType

  # The control subtype (e.g. "i7-6820EQ")
  [string] $ControlSubType

  # The control description (e.g. "Intel(R) Core(TM) i7-6820EQ CPU @ 2.80GHz")
  [string] $ControlDescription

  # The control manufacturer (e.g. "Bosch Rexroth AG")
  [string] $ControlManufacturer

  # The control operating system (e.g. "W10LTSC2019")
  [string] $ControlOs

  # The control operating system bits (e.g. "64")
  [string] $ControlOsBits

  # The system registy entry (e.g. "HKLM\SOFTWARE\Robert Bosch GmbH\OpconPlus")
  [string] $SysRegEntry

  # Constructor
  TargetConfiguration()
  {
    $this._myName = $this.ToString()

    $this.AdminAccount         = $env:OCPENV_TARGET_OPCON_ADMIN_ACCOUNT
    $this.UserAccount          = $env:OCPENV_TARGET_OPCON_USER_ACCOUNT
    $this.BootLabel            = $env:OCPENV_TARGET_OPCON_BOOT_LABEL
    $this.DataLabel            = $env:OCPENV_TARGET_OPCON_DATA_LABEL
    $this.ServiceLabel         = $env:OCPENV_TARGET_OPCON_SERVICE_LABEL
    $this.AppPath              = $env:OCPENV_TARGET_OPCON_APP_PATH
    $this.DataPath             = $env:OCPENV_TARGET_OPCON_DATA_PATH
    $this.SysPath              = $env:OCPENV_TARGET_OPCON_SYS_PATH
    $this.CertPath             = $env:OCPENV_TARGET_OPCON_CERT_PATH
    $this.LicPath              = $env:OCPENV_TARGET_OPCON_LIC_PATH
    $this.Mode                 = $env:OCPENV_TARGET_OPCON_TARGET_MODE
    $this.ControlType          = $env:OCPENV_TARGET_OPCON_CONTROL_TYPE
    $this.ControlSubType       = $env:OCPENV_TARGET_OPCON_CONTROL_SUBTYPE
    $this.ControlDescription   = $env:OCPENV_TARGET_OPCON_CONTROL_DESC
    $this.ControlManufacturer  = $env:OCPENV_TARGET_OPCON_CONTROL_MANUFACTURER
    $this.ControlOs            = $env:OCPENV_TARGET_OPCON_CONTROL_OS
    $this.ControlOsBits        = $env:OCPENV_TARGET_OPCON_CONTROL_OS_BITS
    $this.SysRegEntry          = $env:OCPENV_TARGET_OPCON_SYS_REGENTRY
  }

  # Check if configuration is valid
  [bool] IsValid()
  {
    if ([string]::IsNullOrEmpty($this.AdminAccount       )) { Write-Host "$($this._myName).AdminAccount is not set !!"        -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.UserAccount        )) { Write-Host "$($this._myName).UserAccount is not set !!"         -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.BootLabel          )) { Write-Host "$($this._myName).BootLabel is not set !!"           -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.DataLabel          )) { Write-Host "$($this._myName).DataLabel is not set !!"           -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.ServiceLabel       )) { Write-Host "$($this._myName).ServiceLabel is not set !!"        -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.AppPath            )) { Write-Host "$($this._myName).AppPath is not set !!"             -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.DataPath           )) { Write-Host "$($this._myName).DataPath is not set !!"            -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.SysPath            )) { Write-Host "$($this._myName).SysPath is not set !!"             -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.CertPath           )) { Write-Host "$($this._myName).CertPath is not set !!"            -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.LicPath            )) { Write-Host "$($this._myName).LicPath is not set !!"             -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.Mode               )) { Write-Host "$($this._myName).Mode is not set !!"                -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.ControlType        )) { Write-Host "$($this._myName).ControlType is not set !!"         -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.ControlSubType     )) { Write-Host "$($this._myName).ControlSubType is not set !!"      -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.ControlDescription )) { Write-Host "$($this._myName).ControlDescription is not set !!"  -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.ControlManufacturer)) { Write-Host "$($this._myName).ControlManufacturer is not set !!" -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.ControlOs          )) { Write-Host "$($this._myName).ControlOs is not set !!"           -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.ControlOsBits      )) { Write-Host "$($this._myName).ControlOsBits is not set !!"       -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.SysRegEntry        )) { Write-Host "$($this._myName).SysRegEntry is not set !!"         -ForegroundColor Red; return $false }

    return $true
  }

  # Dump values
  Dump()
  {
    Write-Verbose $SCRIPT:Headline
    Write-Verbose $($this._myName)
    Write-Verbose "AdminAccount        : '$($this.AdminAccount)'"
    Write-Verbose "UserAccount         : '$($this.UserAccount)'"
    Write-Verbose "BootLabel           : '$($this.BootLabel)'"
    Write-Verbose "DataLabel           : '$($this.DataLabel)'"
    Write-Verbose "ServiceLabel        : '$($this.ServiceLabel)'"
    Write-Verbose "AppPath             : '$($this.AppPath)'"
    Write-Verbose "DataPath            : '$($this.DataPath)'"
    Write-Verbose "SysPath             : '$($this.SysPath)'"
    Write-Verbose "CertPath            : '$($this.CertPath)'"
    Write-Verbose "LicPath             : '$($this.LicPath)'"
    Write-Verbose "Mode                : '$($this.Mode)'"
    Write-Verbose "ControlType         : '$($this.ControlType)'"
    Write-Verbose "ControlSubType      : '$($this.ControlSubType)'"
    Write-Verbose "ControlDescription  : '$($this.ControlDescription)'"
    Write-Verbose "ControlManufacturer : '$($this.ControlManufacturer)'"
    Write-Verbose "ControlOs           : '$($this.ControlOs)'"
    Write-Verbose "ControlOsBits       : '$($this.ControlOsBits)'"
    Write-Verbose "SysRegEntry         : '$($this.SysRegEntry)'"
    Write-Verbose $SCRIPT:Headline
    Write-Verbose ""
  }
}

# ------------------------------------------------------------------------- #
# Maps the project configuration
# ------------------------------------------------------------------------- #
class ProjectConfiguration
{
  hidden [string] $_myName

  # The project path
  [string] $ProjectPath

  # The project target path
  [string] $ProjectTargetPath

  # The standard path
  [string] $StdPath

  # The standard utils path
  [string] $StdUtilsPath

  # The RAT client script
  [string] $RatClientScript
  
  # Host configuration (maps the contents of the nxhc file)
  [HostConfiguration] $Host

  # Deploy configuration (maps the contents of the nxdc file)
  [DeployConfiguration] $Deploy

  # Target configuration
  [TargetConfiguration] $Target

  # Constructor
  ProjectConfiguration()
  {
    $this._myName = $this.ToString()

    $this.ProjectTargetPath   = [System.IO.Path]::GetFullPath("$($env:OCPENV_CONNECT_BaseDir)\.")
    $this.ProjectPath         = [System.IO.Path]::GetFullPath("$($this.ProjectTargetPath)\..")
    $this.StdPath             = [System.IO.Path]::GetFullPath("$($env:OCPENV_CONNECT_BaseDir)\..\..\Std")
    $this.StdUtilsPath        = [System.IO.Path]::GetFullPath("$($this.StdPath)\Tools\NxTargetUtils")
    $this.RatClientScript     = [System.IO.Path]::GetFullPath("$($this.StdPath)\Tools\NxTargetUtils\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.ps1")

    $this.Host                = [HostConfiguration]::new()
    $this.Deploy              = [DeployConfiguration]::new()
    $this.Target              = [TargetConfiguration]::new()
  }

  # Check if configuration is valid
  [bool] IsValid()
  {
    if ([string]::IsNullOrEmpty($this.ProjectPath        )) { Write-Host "$($this._myName).ProjectPath is not set !!"       -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.ProjectTargetPath  )) { Write-Host "$($this._myName).ProjectTargetPath is not set !!" -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.StdPath            )) { Write-Host "$($this._myName).StdPath is not set !!"           -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.StdUtilsPath       )) { Write-Host "$($this._myName).StdUtilsPath is not set !!"      -ForegroundColor Red; return $false }
    if ([string]::IsNullOrEmpty($this.RatClientScript    )) { Write-Host "$($this._myName).RatClientScript is not set !!"   -ForegroundColor Red; return $false }

    if (-not $(Test-Path ($this.ProjectPath             ))) { Write-Host "$($this._myName).ProjectPath '$($this.ProjectPath)' does not exist !!"             -ForegroundColor Red; return $false }
    if (-not $(Test-Path ($this.ProjectTargetPath       ))) { Write-Host "$($this._myName).ProjectTargetPath '$($this.ProjectTargetPath)' does not exist !!" -ForegroundColor Red; return $false }
    if (-not $(Test-Path ($this.StdPath                 ))) { Write-Host "$($this._myName).StdPath '$($this.StdPath)' does not exist !!"                     -ForegroundColor Red; return $false }
    if (-not $(Test-Path ($this.StdUtilsPath            ))) { Write-Host "$($this._myName).StdUtilsPath '$($this.StdUtilsPath)' does not exist !!"           -ForegroundColor Red; return $false }
    if (-not $(Test-Path ($this.RatClientScript         ))) { Write-Host "$($this._myName).RatClientScript '$($this.RatClientScript)' does not exist !!"     -ForegroundColor Red; return $false }

    if (-not $this.Host.IsValid()  ) { return $false }
    if (-not $this.Deploy.IsValid()) { return $false }
    if ($this.Deploy.PlcType -ne "CXA")
    {
      if (-not $this.Target.IsValid()) { return $false }
    }
    
    return $true
  }

  # Dump values
  Dump()
  {
    Write-Verbose $SCRIPT:Headline
    Write-Verbose $($this._myName)
    Write-Verbose "ProjectPath       : '$($this.ProjectPath)'"
    Write-Verbose "ProjectTargetPath : '$($this.ProjectTargetPath)'"
    Write-Verbose "StdPath           : '$($this.StdPath)'"
    Write-Verbose "StdUtilsPath      : '$($this.StdUtilsPath)'"
    Write-Verbose "RatClientScript   : '$($this.RatClientScript)'"
    Write-Verbose $SCRIPT:Headline
    Write-Verbose ""
    $this.Host.Dump()
    $this.Deploy.Dump()
    $this.Target.Dump()
  }
}

# ------------------------------------------------------------------------- #
# Configuration for deploying files
# ------------------------------------------------------------------------- #
class FileConfiguration
{
  # The source path
  [string]   $SrcPath
  # The destination path
  [string]   $DstPath
  # The Mirror flag
  [bool]     $Mir 
  # The Subdirectories flag
  [bool]     $S
  # The Empty flag
  [bool]     $E
  # The Crc flag
  [bool]     $CRC
  # File(s) to include  
  [string[]] $IncludeFile
  # File(s) to exclude  
  [string[]] $ExcludeFile
  # Directorie(s) to exclude  
  [string[]] $ExcludeDir
  # Additional robocopy flags
  [string[]] $AdditionalFlags
  # Copy/compare only if source directory exists
  [bool] $Optional

  static [string] ResolvePlaceholder([ProjectConfiguration] $prjCfg, [string] $path, [switch] $LocalPath)
  {
    $path = $path -replace "<ProjectPath>"       , "$($prjCfg.ProjectPath)"
    $path = $path -replace "<ProjectTargetPath>" , "$($prjCfg.ProjectTargetPath)"
    $path = $path -replace "<StdPath>"           , "$($prjCfg.StdPath)"
    $path = $path -replace "<StdUtilsPath>"      , "$($prjCfg.StdUtilsPath)"
    if (-not $localPath)
    {
      # Resolve paths for remote access
      $path = $path -replace "<OpconAppPath>"  , "\\$($prjCfg.Host.Hostname)\OpconApp$" 
      $path = $path -replace "<OpconSysPath>"  , "\\$($prjCfg.Host.Hostname)\c$\Windows\Opcon"
      $path = $path -replace "<OpconDataPath>" , "\\$($prjCfg.Host.Hostname)\OpconData$"
    }
    else
    {
      # Resolve paths for local access (e.g. for calling via RAT on the target system itself)
      $path = $path -replace "<OpconAppPath>"  , "$($prjCfg.Target.AppPath)" 
      $path = $path -replace "<OpconSysPath>"  , "c:\Windows\Opcon"
      $path = $path -replace "<OpconDataPath>" , "$($prjCfg.Target.DataPath)" 
    }
    return $path
  }

  static [string] ResolvePlaceholderRemote([ProjectConfiguration] $prjCfg, [string] $path)
  {
    return [FileConfiguration]::ResolvePlaceholder($prjCfg, $path, $false)
  }
  static [string] ResolvePlaceholderLocal([ProjectConfiguration] $prjCfg, [string] $path)
  {
    return [FileConfiguration]::ResolvePlaceholder($prjCfg, $path, $true)
  }

  FileConfiguration([ProjectConfiguration] $prjCfg, [bool] $Mir, [bool] $S, [bool] $E, [bool] $Crc, [string] $srcPath, [string] $dstPath, [string[]] $includeFile)
  {
    $this.Mir = $Mir
    $this.S   = $S
    $this.E   = $E
    $this.Crc = $Crc
    $this.SrcPath = [FileConfiguration]::ResolvePlaceholder($prjCfg, $srcPath, $false)
    $this.DstPath = [FileConfiguration]::ResolvePlaceholder($prjCfg, $dstPath, $false)
    $this.IncludeFile += $includeFile
  }
  
  FileConfiguration([ProjectConfiguration] $prjCfg, [bool] $Mir, [bool] $S, [bool] $E, [bool] $Crc, [string] $srcPath, [string] $dstPath, [string[]] $includeFile,  [string[]] $excludeFile)
  {
    $this.Mir = $Mir
    $this.S   = $S
    $this.E   = $E
    $this.Crc = $Crc
    $this.SrcPath = [FileConfiguration]::ResolvePlaceholder($prjCfg, $srcPath, $false)
    $this.DstPath = [FileConfiguration]::ResolvePlaceholder($prjCfg, $dstPath, $false)
    $this.IncludeFile += $includeFile
    $this.ExcludeFile += $excludeFile
  }

  FileConfiguration([ProjectConfiguration] $prjCfg, [bool] $Mir, [bool] $S, [bool] $E, [bool] $Crc, [string] $srcPath, [string] $dstPath, [string[]] $includeFile,  [string[]] $excludeFile,  [string[]] $excludeDir)
  {
    $this.Mir = $Mir
    $this.S   = $S
    $this.E   = $E
    $this.Crc = $Crc
    $this.SrcPath = [FileConfiguration]::ResolvePlaceholder($prjCfg, $srcPath, $false)
    $this.DstPath = [FileConfiguration]::ResolvePlaceholder($prjCfg, $dstPath, $false)
    $this.IncludeFile += $includeFile
    $this.ExcludeFile += $excludeFile
    $this.ExcludeDir  += $excludeDir
  }
}

# ------------------------------------------------------------------------- #
# Configuration for deploying an executable (service/interactive process)
# ------------------------------------------------------------------------- #
class ExecutableConfiguration
{
  # The name of the executable
  [string] $Executable

  # The configuration files
  [FileConfiguration[]] $CfgFiles

  # The standard files
  [FileConfiguration[]] $StdFiles

  # Last error
  [ErrorCode] $LastError = [ErrorCode]::NO_ERROR

  # The project configuration
  hidden [ProjectConfiguration] $_prjCfg

  # The name of the binary for remote access from dev.system to target
  hidden [string] $_remoteExecutable
  
  # The name of the binary for local access via RAT call
  hidden [string] $_localExecutable
  
  # Resolve placeholders
  _resolvePlaceholders()
  {
    $this._remoteExecutable = [FileConfiguration]::ResolvePlaceholderRemote( $this._prjCfg, $this.Executable)
    $this._localExecutable  = [FileConfiguration]::ResolvePlaceholderLocal(  $this._prjCfg, $this.Executable)
  }

  # Init method for powershell constructor chaining
  hidden _init([ProjectConfiguration] $prjCfg)
  {
    $this._prjCfg = $prjCfg
  }

  # Default constructor
  ExecutableConfiguration() { }
  
  # Constructor
  ExecutableConfiguration([ProjectConfiguration] $prjCfg)
  {
    $this._init($prjCfg)
  }

  # Check empty path for standard files
  [ErrorCode] CheckEmptyStdPath()
  {
    if ($null -eq $this.StdFiles) { return [ErrorCode]::NO_ERROR }
    return CheckEmptyPath -Files $this.StdFiles -Hint $GLOBAL:StdPathEmptyHint
  }

  # Check empty path for configuration files
  [ErrorCode] CheckEmptyCfgPath()
  {
    if ($null -eq $this.CfgFiles) { return [ErrorCode]::NO_ERROR }
    return CheckEmptyPath -Files $this.CfgFiles -Hint $GLOBAL:CfgPathEmptyHint
  }

  # Check if standard files need an update
  [bool] StdFilesNeedUpdate()
  {
    if ($null -eq $this.StdFiles) { return $false }
    return CheckFilesForUpdate -Files $this.StdFiles
  }

  # Check if configuration files are present
  [bool] CfgFilesNeedUpdate()
  {
    if ($null -eq $this.CfgFiles) { return $false }
    return CheckFilesForUpdate -Files $this.CfgFiles
  }

  # Copy standard files to target
  [ErrorCode] CopyStdFiles()
  {
    if ($null -eq $this.StdFiles)
    { 
      return [ErrorCode]::NO_ERROR
    }
    return CopyFilesToTarget -Files $this.StdFiles
  }

  # Copy configuration files to target
  [ErrorCode] CopyCfgFiles()
  {
    if ($null -eq $this.CfgFiles)
    { 
      return [ErrorCode]::NO_ERROR
    }
    return CopyFilesToTarget -Files $this.CfgFiles
  }

  # Execute a file via command shell
  [ErrorCode] ExecuteFile([string] $File, [bool] $Privileged, [uint32] $TimeoutInSeconds)
  {
    $startTime = Get-Date

    $par = @{RatClientScript = $this._prjCfg.RatClientScript;  Hostname = $this._prjCfg.Host.Hostname; TimeoutInSeconds = $TimeoutInSeconds}
  
    $fileLocal  = [FileConfiguration]::ResolvePlaceholderLocal($this._prjCfg, $File)
    $fileRemote = [FileConfiguration]::ResolvePlaceholderRemote($this._prjCfg, $File)

    # Check if file exists on target
    if (-not (Test-Path -Path $fileRemote))
    {
      WriteErrorMessage "The file '$fileRemote' is missing."
      return [ErrorCode]::FILE_NOT_FOUND
    }

    $exitCode = -1
    $cmd = "cmd /c `"$fileLocal`""
    $err = RatRunProcess @par -Command $cmd -Privileged:$Privileged -ExitCode ([ref] $exitCode)
    if ($err -ne [ErrorCode]::NO_ERROR) { return $err }
  
    $endTime = Get-Date
    Write-Debug $($GLOBAL:DebugMessageET -f "$cmd", $exitCode, $($endTime - $startTime))
  
    if ($exitCode -ne 0)
    { 
      WriteErrorMessage $($GLOBAL:RatErrorMessage -f $cmd, $exitCode)
      return [ErrorCode]::RAT_COMMAND_ERROR
    }
  
    return [ErrorCode]::NO_ERROR
  }

  # Execute a file via command shell 
  [ErrorCode] ExecuteFile([string] $File)
  {
    return $this.ExecuteFile($File, $false, $GLOBAL:DefaultCommandTimeoutRat) 
  }

  # Execute a file via command shell 
  [ErrorCode] ExecuteFile([string] $File, [bool] $Privileged)
  {
    return $this.ExecuteFile($File, $Privileged, $GLOBAL:DefaultCommandTimeoutRat) 
  }

  # Checks if executable is running (virtual, must be overwritten)
  [bool] IsRunning()
  {
    throw "Missing override for IsRunning()"
    return $false
  }

  # Start the executable (virtual, must be overwritten)
  [ErrorCode] Start()
  {
    throw "Missing override for Start()"
    return [ErrorCode]::NO_ERROR
  }

  # Stop the executable (virtual, must be overwritten)
  [ErrorCode] Stop()
  {
    throw "Missing override for Stop()"
    return [ErrorCode]::NO_ERROR
  }
}

# ------------------------------------------------------------------------- #
# Configuration for deploying a service
# ------------------------------------------------------------------------- #
class ServiceConfiguration : ExecutableConfiguration
{
  # The name of the service
  [string] $Name

  # .NET InstallUtil.Exe for installation / uninstallation
  [string] $InstallUtil

  # The name of the install utility for remote access from dev.system to target
  hidden [string] $_remoteInstallUtil
  
  # The name of the install utility for local access via RAT call
  hidden [string] $_localInstallUtil
  
  # Default constructor
  ServiceConfiguration() {}

  # Constructor
  ServiceConfiguration([ProjectConfiguration] $prjCfg)
  {
    $this._init($prjCfg)
  }

  # Checks if service is running (override of base class)
  [bool] IsRunning()
  {
    [bool] $ret = $false
    $par = @{RatClientScript = $this._prjCfg.RatClientScript; Hostname = $this._prjCfg.Host.Hostname}
    $this.LastError = CheckIfServiceIsRunning @par -ServiceName $this.Name -IsRunning ([ref] $ret)
    return $ret
  }

  # Checks if service is stopped
  [bool] IsStopped()
  {
    [bool] $ret = $false
    $par = @{RatClientScript = $this._prjCfg.RatClientScript; Hostname = $this._prjCfg.Host.Hostname}
    $this.LastError = CheckIfServiceIsStopped @par -ServiceName $this.Name -IsStopped ([ref] $ret)
    return $ret
  }

  # Start the service (override of base class)
  [ErrorCode] Start()
  {
    $par = @{RatClientScript = $this._prjCfg.RatClientScript; Hostname = $this._prjCfg.Host.Hostname; TimeoutInSeconds = $this._prjCfg.Deploy.ServiceTimeout}
    $this.LastError = StartService @par -ServiceName $this.Name
    return $this.LastError
  }

  # Stop the service (override of base class)
  [ErrorCode] Stop()
  {
    $par = @{RatClientScript = $this._prjCfg.RatClientScript; Hostname = $this._prjCfg.Host.Hostname; TimeoutInSeconds = $this._prjCfg.Deploy.ServiceTimeout}
    $this.LastError = StopService @par -ServiceName $this.Name
    return $this.LastError
  }

  # Checks if service is installed
  [bool] IsInstalled()
  {
    [bool] $ret = $false
    $par = @{RatClientScript = $this._prjCfg.RatClientScript; Hostname = $this._prjCfg.Host.Hostname}
    $this.LastError = CheckIfServiceIsInstalled @par -ServiceName $this.Name -IsInstalled ([ref] $ret)
    return $ret
  }

  # Deactivate the service
  [ErrorCode] Deactivate()
  {
    $par = @{RatClientScript = $this._prjCfg.RatClientScript; Hostname = $this._prjCfg.Host.Hostname; TimeoutInSeconds = $this._prjCfg.Deploy.ServiceTimeout}
    $this.LastError = DeactivateService @par -ServiceName $this.Name
    return $this.LastError
  }

  # Activate the service
  [ErrorCode] Activate()
  {
    $par = @{RatClientScript = $this._prjCfg.RatClientScript; Hostname = $this._prjCfg.Host.Hostname; TimeoutInSeconds = $this._prjCfg.Deploy.ServiceTimeout}
    $this.LastError = ActivateService @par -ServiceName $this.Name
    return $this.LastError
  }

  # Resolve placeholders (override of base class)
  hidden _resolvePlaceholders()
  {
    # call base class
    ([ExecutableConfiguration] $this)._resolvePlaceholders()

    if ($null -ne $this.InstallUtil)
    {
      $this._remoteInstallUtil = [FileConfiguration]::ResolvePlaceholderRemote( $this._prjCfg, $this.InstallUtil)
      $this._localInstallUtil  = [FileConfiguration]::ResolvePlaceholderLocal(  $this._prjCfg, $this.InstallUtil)
    }
  }
  
  # Install the service
  [ErrorCode] Install()
  {
    # Resolve placeholders
    $this._resolvePlaceholders()

    $par = @{RatClientScript = $this._prjCfg.RatClientScript; Hostname = $this._prjCfg.Host.Hostname; TimeoutInSeconds = $this._prjCfg.Deploy.ServiceTimeout}
    $this.LastError = InstallService @par -ServiceName $this.Name -RemoteServiceExe $this._remoteExecutable -LocalServiceExe $this._localExecutable -RemoteInstallUtil $this._remoteInstallUtil -LocalInstallUtil $this._localInstallUtil
    return $this.LastError
  }

  # Uninstall the service
  [ErrorCode] Uninstall()
  {
    # Resolve placeholders
    $this._resolvePlaceholders()

    $par = @{RatClientScript = $this._prjCfg.RatClientScript; Hostname = $this._prjCfg.Host.Hostname; TimeoutInSeconds = $this._prjCfg.Deploy.ServiceTimeout}
    $this.LastError = UninstallService @par -ServiceName $this.Name -RemoteServiceExe $this._remoteExecutable -LocalServiceExe $this._localExecutable -RemoteInstallUtil $this._remoteInstallUtil -LocalInstallUtil $this._localInstallUtil
    return $this.LastError
  }
}

# ------------------------------------------------------------------------- #
# Configuration for deploying a process
# ------------------------------------------------------------------------- #
class ProcessConfiguration : ExecutableConfiguration
{
  # Forces stop process (kill the process)
  [bool] $ForceStop

  # Forces stop process (kill the process) after the timeout has elapsed
  [bool] $ForceStopAfterTimeout

  # Timeout for stopping process
  [int] $StopTimeoutInSeconds
  
  # Default constructor
  ProcessConfiguration() {}

  # Constructor
  ProcessConfiguration([ProjectConfiguration] $prjCfg)
  {
    $this._init($prjCfg)
    $this.StopTimeoutInSeconds = $prjCfg.Deploy.StopProcessTimeout
  }

  # Checks if process is running (override of base class)
  [bool] IsRunning()
  {
    [bool] $ret = $false
    $par = @{RatClientScript = $this._prjCfg.RatClientScript; Hostname = $this._prjCfg.Host.Hostname}
    $this.LastError = CheckIfProcessIsRunning @par -Process $this.Executable -IsRunning ([ref] $ret)
    return $ret
  }

  # Start the process (override of base class)
  [ErrorCode] Start()
  {
    # Resolve placeholders
    $this._resolvePlaceholders()

    $par = @{RatClientScript = $this._prjCfg.RatClientScript; Hostname = $this._prjCfg.Host.Hostname }
    $this.LastError = StartProcess @par -RemoteExe $this._remoteExecutable -LocalExe $this._localExecutable
    return $this.LastError
  }

  # Stop the process (override of base class)
  [ErrorCode] Stop()
  {
    $par = @{RatClientScript = $this._prjCfg.RatClientScript; Hostname = $this._prjCfg.Host.Hostname; TimeoutInSeconds = $this.StopTimeoutInSeconds}
    $this.LastError = StopProcess @par -ProcessName $this.Executable -Force:$this.ForceStop -ForceAfterTimeout:$this.ForceStopAfterTimeout
    return $this.LastError
  }
}

#endregion Configuration Classes

#region RAT Client calls

# ------------------------------------------------------------------------- #
# Run process on target system
# ------------------------------------------------------------------------- #
Function RatRunProcess()
{
  [CmdletBinding()]
  Param (
    # The RAT client script
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $RatClientScript,

    # The host name or ip address of the remote system
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $Hostname,

    # The timeout for establishing the connection in seconds.
    [uint32] $ConnectTimeout = $GLOBAL:DefaultConnectTimeoutRat,

    # The timeout in seconds for executing the command.
    [uint32] $TimeoutInSeconds = $GLOBAL:DefaultCommandTimeoutRat,

    # The command to start the process.
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $Command,

    # The privileges for the execution of the process.
    # If true, the process will be started with system privileges.
    # If false, the process will be started with the privileges of the active logged on user.
    [switch] $Privileged,

    # The show window flag. If true, the window is visible.
    [switch] $ShowWindow,

    # The exit code of the process
    [ref] $ExitCode
  )

  # Include the script
  . $RatClientScript

  $pathToScript = Split-Path -Path $RatClientScript -Parent
  Push-Location $pathToScript
  $tmp = Run-ProcessNxaRat -Hostname $Hostname -ConnectTimeout $ConnectTimeout -CommandTimeout ($TimeoutInSeconds * 1000) -Command $Command -Privileged:$Privileged -ShowWindow:$ShowWindow
  Pop-Location
  if ($null -eq $tmp)
  {
    # error message is issued by Run-ProcessNxaRat via Write-Error (which doesn't show up always ??)
    # workaround, don't want to change 4 year old script
    $msg = "RunProcess command '$Command' failed`n$($Global:Error[0])"
    WriteErrormessage $msg
    return [ErrorCode]::RAT_CLIENT_ERROR
  }

  $ExitCode.Value = $tmp.ExitCode
  return [ErrorCode]::NO_ERROR
}

# ------------------------------------------------------------------------- #
# Checks if service is running
# ------------------------------------------------------------------------- #
Function CheckIfServiceIsRunning()
{
  [CmdletBinding()]
  Param (
    # The RAT client script
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $RatClientScript,

    # The host name or ip address of the remote system
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $Hostname,

    # The service name
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $ServiceName,

    # Flag is running
    [Parameter(Mandatory=$true)]
    [ref] $IsRunning
  )

  $IsRunning.Value = $false
  $exitCode = -1
  $startTime = Get-Date

  $cmd = "cmd /c sc query `"$ServiceName`" | FIND `"STATE`" | FIND `"RUNNING`""
  [ErrorCode] $err = RatRunProcess -RatClientScript $RatClientScript -Hostname $Hostname -Command $cmd -Privileged -ExitCode ([ref] $exitCode)
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err }
  
  $endTime = Get-Date
  Write-Debug $($GLOBAL:DebugMessageET -f 'CheckIfServiceIsRunning', $exitCode, $($endTime - $startTime))

  if ($exitCode -eq 0) { $IsRunning.Value = $true }
  return [ErrorCode]::NO_ERROR
}

# ------------------------------------------------------------------------- #
# Checks if service is stopped
# ------------------------------------------------------------------------- #
Function CheckIfServiceIsStopped()
{
  [CmdletBinding()]
  Param (
    # The RAT client script
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $RatClientScript,

    # The host name or ip address of the remote system
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $Hostname,

    # The service name
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $ServiceName,

    # Flag is stopped
    [Parameter(Mandatory=$true)]
    [ref] $IsStopped
  )

  $IsStopped.Value = $false
  $exitCode = -1
  $startTime = Get-Date

  $cmd = "cmd /c sc query `"$ServiceName`" | FIND `"STATE`" | FIND `"STOPPED`""
  [ErrorCode] $err = RatRunProcess -RatClientScript $RatClientScript -Hostname $Hostname -Command $cmd -Privileged -ExitCode ([ref] $exitCode)
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err }
  
  $endTime = Get-Date
  Write-Debug $($GLOBAL:DebugMessageET -f 'CheckIfServiceIsStopped', $exitCode, $($endTime - $startTime))

  if ($exitCode -eq 0) { $IsStopped.Value = $true }
  return [ErrorCode]::NO_ERROR
}

# ------------------------------------------------------------------------- #
# Checks if service is installed
# ------------------------------------------------------------------------- #
Function CheckIfServiceIsInstalled()
{
  [CmdletBinding()]
  Param (
    # The RAT client script
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $RatClientScript,

    # The host name or ip address of the remote system
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $Hostname,

    # The service name
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $ServiceName,

    # Flag is installed
    [Parameter(Mandatory=$true)]
    [ref] $IsInstalled
  )

  $IsInstalled.Value = $false
  $exitCode = -1
  $startTime = Get-Date

  $cmd = "cmd /c sc query `"$ServiceName`""
  [ErrorCode] $err = RatRunProcess -RatClientScript $RatClientScript -Hostname $Hostname  -Command $cmd -Privileged -ExitCode ([ref] $exitCode)
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err }
  
  $endTime = Get-Date
  Write-Debug $($GLOBAL:DebugMessageET -f 'CheckIfServiceIsInstalled', $exitCode, $($endTime - $startTime))

  if ($exitCode -eq 0) { $IsInstalled.Value = $true }
  return [ErrorCode]::NO_ERROR
}

# ------------------------------------------------------------------------- #
# Configure service start mode
# ------------------------------------------------------------------------- #
Function ConfigureServiceStartMode()
{
  [CmdletBinding()]
  Param (
    # The RAT client script
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $RatClientScript,

    # The host name or ip address of the remote system
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $Hostname,

    # The service name
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $ServiceName,

    # The start mode
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $Mode
  )

  $exitCode = -1
  $startTime = Get-Date

  $par = @{RatClientScript = $RatClientScript;  Hostname = $Hostname}

  # Check write filter
  [bool] $wfActive = $false
  $err = CheckIfWriteFilterIsActive @par -IsActive ([ref] $wfActive)
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err}
  if ($wfActive)
  {
    WriteErrorMessage "Service cannot be configured because write filter is enabled"
    return [ErrorCode]::WRITE_FILTER_ENABLED
  }

  $cmd = "cmd /c sc config `"$ServiceName`" start= $Mode"
  [ErrorCode] $err = RatRunProcess @par -Command $cmd -Privileged -ExitCode ([ref] $exitCode)
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err }
  
  $endTime = Get-Date
  Write-Debug $($GLOBAL:DebugMessageET -f 'ConfigureServiceStartMode', $exitCode, $($endTime - $startTime))

  if ($exitCode -ne 0)
  { 
    WriteErrorMessage $($GLOBAL:RatErrorMessage -f $cmd, $exitCode)
    return [ErrorCode]::RAT_COMMAND_ERROR
  }
  return [ErrorCode]::NO_ERROR
}

# ------------------------------------------------------------------------- #
# Stop service
# ------------------------------------------------------------------------- #
Function StopService()
{
  [CmdletBinding()]
  Param (
    # The RAT client script
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $RatClientScript,

    # The host name or ip address of the remote system
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $Hostname,

    # The service name
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $ServiceName,

    # The timeout in seconds
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [int] $TimeoutInSeconds
  )

  $startTime = Get-Date

  $par = @{RatClientScript = $RatClientScript;  Hostname = $Hostname}
  $to  = @{TimeoutInSeconds = $TimeoutInSeconds}

  $wasRunning = $false
  [ErrorCode] $err = CheckIfServiceIsRunning @par -ServiceName $ServiceName -IsRunning ([ref] $wasRunning)
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err }

  $exitCode = -1
  $cmd = "cmd /c sc stop `"$ServiceName`""
  $err = RatRunProcess @par @to -Command $cmd -Privileged -ExitCode ([ref] $exitCode)
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err }

  # Sometimes service controller exits before service is stopped completely -> wait for it
  # Leaving running state does not mean it's stopped ??
  if ( ($exitCode -eq 0) -and $wasRunning)
  {
    for($i = 0; $i -le $TimeoutInSeconds; $i++)
    {
      $isStopped = $false
      $err = CheckIfServiceIsStopped @par -ServiceName $ServiceName -IsStopped ([ref] $IsStopped)
      if (-not $isStopped)
      {
        Start-Sleep -Seconds 1
      }
      else
      {
        $endTime = Get-Date
        Write-Debug $($GLOBAL:DebugMessageET -f 'StopService', $exitCode, $($endTime - $startTime))
        return [ErrorCode]::NO_ERROR
      }
    }
    WriteErrorMessage "The service $ServiceName did not stop within $TimeoutInSeconds s."
    return [ErrorCode]::SERVICE_NOT_STOPPED
  }

  $endTime = Get-Date
  Write-Debug $($GLOBAL:DebugMessageET -f 'StopService', $exitCode, $($endTime - $startTime))
  
  if ( ($exitCode -ne 0) -and ($exitCode -ne 1060) -and ($exitCode -ne 1062) ) # windows error 1060 = ERROR_SERVICE_DOES_NOT_EXIST 1062 = ERROR_SERVICE_NOT_ACTIVE
  { 
    WriteErrorMessage $($GLOBAL:RatErrorMessage -f $cmd, $exitCode)
    return [ErrorCode]::RAT_COMMAND_ERROR
  }

  return [ErrorCode]::NO_ERROR
}

# ------------------------------------------------------------------------- #
# Start service
# ------------------------------------------------------------------------- #
Function StartService()
{
  [CmdletBinding()]
  Param (
    # The RAT client script
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $RatClientScript,

    # The host name or ip address of the remote system
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $Hostname,

    # The service name
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $ServiceName,

    # The timeout in seconds
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [int] $TimeoutInSeconds
  )
  $startTime = Get-Date

  $par = @{RatClientScript = $RatClientScript;  Hostname = $Hostname}
  $to  = @{TimeoutInSeconds = $TimeoutInSeconds}

  $wasStopped = $false
  [ErrorCode] $err = CheckIfServiceIsStopped @par -ServiceName $ServiceName -IsStopped ([ref] $wasStopped)
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err }

  $exitCode = -1

  $cmd = "cmd /c sc start `"$ServiceName`""
  $err = RatRunProcess  @par @to -Command $cmd -Privileged -ExitCode ([ref] $exitCode)
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err }
  
  # Sometimes service controller exits before service is started completely -> wait for it
  # Leaving stopped state does not mean it's running ??
  if ( ($exitCode -eq 0) -and $wasStopped)
  {
    for($i = 0; $i -le $TimeoutInSeconds; $i++)
    {
      $isRunning = $false
      $err = CheckIfServiceIsRunning @par -ServiceName $ServiceName -IsRunning ([ref] $isRunning)
      if (-not $isRunning)
      {
        Start-Sleep -Seconds 1
      }
      else
      {
        $endTime = Get-Date
        Write-Debug $($GLOBAL:DebugMessageET -f 'StartService', $exitCode, $($endTime - $startTime))
        return [ErrorCode]::NO_ERROR
      }
    }
    WriteErrorMessage "The service $ServiceName did not start within $TimeoutInSeconds s."
    return [ErrorCode]::SERVICE_NOT_STOPPED
  }

  $endTime = Get-Date
  Write-Debug $($GLOBAL:DebugMessageET -f 'StartService', $exitCode, $($endTime - $startTime))

  if ( ($exitCode -ne 0) -and ($exitCode -ne 1056) ) #windows error 1056 = ERROR_SERVICE_ALREADY_RUNNING
  { 
    WriteErrorMessage $($GLOBAL:RatErrorMessage -f $cmd, $exitCode)
    return [ErrorCode]::RAT_COMMAND_ERROR
  }

  return [ErrorCode]::NO_ERROR
}

# ------------------------------------------------------------------------- #
# Deactivate service
# ------------------------------------------------------------------------- #
Function DeactivateService()
{
  [CmdletBinding()]
  Param (
    # The RAT client script
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $RatClientScript,

    # The host name or ip address of the remote system
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $Hostname,

    # The service name
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $ServiceName,

    # The timeout in seconds
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [int] $TimeoutInSeconds
  )

  $par = @{RatClientScript = $RatClientScript;  Hostname = $Hostname}
  $to  = @{TimeoutInSeconds = $TimeoutInSeconds}

  # Check write filter
  [bool] $wfActive = $false
  $err = CheckIfWriteFilterIsActive @par -IsActive ([ref] $wfActive)
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err}
  if ($wfActive)
  {
    WriteErrorMessage "Service cannot be deactivated because write filter is enabled"
    return [ErrorCode]::WRITE_FILTER_ENABLED
  }

  [ErrorCode] $err = ConfigureServiceStartMode @par -ServiceName $ServiceName -Mode 'demand'
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err}

  $err = StopService @par @to -ServiceName $ServiceName
  return $err
}

# ------------------------------------------------------------------------- #
# Activate service
# ------------------------------------------------------------------------- #
Function ActivateService()
{
  [CmdletBinding()]
  Param (
    # The RAT client script
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $RatClientScript,

    # The host name or ip address of the remote system
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $Hostname,

    # The service name
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $ServiceName,

    # The timeout in seconds
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [int] $TimeoutInSeconds
  )

  $par = @{RatClientScript = $RatClientScript;  Hostname = $Hostname}
  $to  = @{TimeoutInSeconds = $TimeoutInSeconds}

  # Check write filter
  [bool] $wfActive = $false
  $err = CheckIfWriteFilterIsActive @par -IsActive ([ref] $wfActive)
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err}
  if ($wfActive)
  {
    WriteErrorMessage "Service cannot be activated because write filter is enabled"
    return [ErrorCode]::WRITE_FILTER_ENABLED
  }

  [ErrorCode] $err = ConfigureServiceStartMode @par -ServiceName $ServiceName -Mode 'auto'
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err}

  $err = StartService @par @to -ServiceName $ServiceName
  return $err
}

# ------------------------------------------------------------------------- #
# Uninstall service
# ------------------------------------------------------------------------- #
Function UninstallService()
{
  [CmdletBinding()]
  Param (
    # The RAT client script
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $RatClientScript,

    # The host name or ip address of the remote system
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $Hostname,

    # The service name
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $ServiceName,

    # The timeout in seconds
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [int] $TimeoutInSeconds,

    # The service executable (remote path)
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $RemoteServiceExe,
    
    # The service executable (local path)
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $LocalServiceExe,
    
    # The install utility executable (remote path)
    [string] $RemoteInstallUtil,
    
    # The install utility executable (local path)
    [string] $LocalInstallUtil
  )
  $startTime = Get-Date

  $par = @{RatClientScript = $RatClientScript;  Hostname = $Hostname}
  $to  = @{TimeoutInSeconds = $TimeoutInSeconds}

  # Check if the service is installed
  $isInstalled = $false
  [ErrorCode] $err = CheckIfServiceIsInstalled @par -ServiceName $ServiceName -IsInstalled ([ref] $IsInstalled)
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err}
  if (-not $isInstalled) { return [ErrorCode]::NO_ERROR }

  # Check write filter
  [bool] $wfActive = $false
  $err = CheckIfWriteFilterIsActive @par -IsActive ([ref] $wfActive)
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err}
  if ($wfActive)
  {
    WriteErrorMessage "Service cannot be uninstalled because write filter is enabled"
    return [ErrorCode]::WRITE_FILTER_ENABLED
  }

  # Stop the service
  $err = StopService @par @to -ServiceName $ServiceName
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err}

  # Uninstall the service
  if (-not [string]::IsNullOrEmpty($RemoteInstallUtil) -and (Test-Path -Path $RemoteServiceExe) -and (Test-Path -Path $RemoteInstallUtil))
  {
    $cmd = "cmd /c `"`"$LocalInstallUtil`" -u `"$LocalServiceExe`"`""
  }
  else
  {
    # Fallback if exe and/or install util does not exist
    $cmd = "cmd /c sc delete `"$ServiceName`""
  }

  $exitCode = -1
  $err = RatRunProcess @par @to -Command $cmd -Privileged -ExitCode ([ref] $exitCode)
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err }

  $endTime = Get-Date
  Write-Debug $($GLOBAL:DebugMessageET -f 'UninstallService', $exitCode, $($endTime - $startTime))

  if ($exitCode -ne 0)
  { 
    WriteErrorMessage $($GLOBAL:RatErrorMessage -f $cmd, $exitCode)
    return [ErrorCode]::RAT_COMMAND_ERROR
  }

  return [ErrorCode]::NO_ERROR
}

# ------------------------------------------------------------------------- #
# Install service
# ------------------------------------------------------------------------- #
Function InstallService()
{
  [CmdletBinding()]
  Param (
    # The RAT client script
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $RatClientScript,

    # The host name or ip address of the remote system
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $Hostname,

    # The service name
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $ServiceName,

    # The timeout in seconds
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [int] $TimeoutInSeconds,

    # The service executable (remote path)
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $RemoteServiceExe,
    
    # The service executable (local path)
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $LocalServiceExe,
    
    # The install utility executable (remote path)
    [string] $RemoteInstallUtil,
    
    # The install utility executable (local path)
    [string] $LocalInstallUtil
  )
  $startTime = Get-Date

  $par = @{RatClientScript = $RatClientScript;  Hostname = $Hostname}
  $to  = @{TimeoutInSeconds = $TimeoutInSeconds}

  # Check if executable exists
  if (-not (Test-Path -Path $RemoteServiceExe))
  {
    WriteErrorMessage "The service executable '$RemoteServiceExe' is missing."
    return [ErrorCode]::NO_ERROR
  }

  # Check if install utility exists
  if (-not [string]::IsNullOrEmpty($RemoteInstallUtil) )
  {
    if (-not (Test-Path -Path $RemoteInstallUtil))
    {
      WriteErrorMessage "The install utility executable '$RemoteInstallUtil' is missing."
      return [ErrorCode]::FILE_NOT_FOUND
    }
  }

  # Check write filter
  [bool] $wfActive = $false
  $err = CheckIfWriteFilterIsActive @par -IsActive ([ref] $wfActive)
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err}
  if ($wfActive)
  {
    WriteErrorMessage "Service cannot be installed because write filter is enabled"
    return [ErrorCode]::WRITE_FILTER_ENABLED
  }

  # Install the service
  if (-not [string]::IsNullOrEmpty($RemoteInstallUtil) )
  {
    $cmd = "cmd /c `"`"$LocalInstallUtil`" `"$LocalServiceExe`"`""
  }
  else
  {
    $cmd = "cmd /c sc create `"$ServiceName`" binPath= `"$LocalServiceExe`" type= own start= auto"
  }

  $exitCode = -1
  [ErrorCode] $err = RatRunProcess @par @to -Command $cmd -Privileged -ExitCode ([ref] $exitCode)
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err }

  $endTime = Get-Date
  Write-Debug $($GLOBAL:DebugMessageET -f 'InstallService', $exitCode, $($endTime - $startTime))

  if ($exitCode -ne 0)
  { 
    WriteErrorMessage $($GLOBAL:RatErrorMessage -f $cmd, $exitCode)
    return [ErrorCode]::RAT_COMMAND_ERROR
  }

  # Start the service
  $err = StartService @par @to -ServiceName $ServiceName
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err}

  return [ErrorCode]::NO_ERROR
}

# ------------------------------------------------------------------------- #
# Check if WriteFilter is active
# ------------------------------------------------------------------------- #
Function CheckIfWriteFilterIsActive()
{
  [CmdletBinding()]
  Param (
    # The RAT client script
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $RatClientScript,

    # The host name or ip address of the remote system
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $Hostname,

    # Flag is active
    [Parameter(Mandatory=$true)]
    [ref] $IsActive
  )    

  $IsActive.Value = $false
  $exitCode = -1
  $startTime = Get-Date

  $batch = '%OPCON_SYS_PATH%\OpconFbwfIsEnabled.Bat'
  $cmd = "cmd /c `"$batch`""
  [ErrorCode] $err = RatRunProcess -RatClientScript $RatClientScript -Hostname $Hostname -Command $cmd -ExitCode ([ref] $exitCode)
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err }
  
  $endTime = Get-Date
  Write-Debug $($GLOBAL:DebugMessageET -f 'CheckIfWriteFilterIsActive', $exitCode, $($endTime - $startTime))

  if ($exitCode -eq 0) { $IsActive.Value = $true }
  return [ErrorCode]::NO_ERROR
}

# ------------------------------------------------------------------------- #
# Check if process is running
# ------------------------------------------------------------------------- #
Function CheckIfProcessIsRunning()
{
  [CmdletBinding()]
  Param (
    # The RAT client script
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $RatClientScript,

    # The host name or ip address of the remote system
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $Hostname,

    # The process name
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $Processname,

    # Flag is running
    [Parameter(Mandatory=$true)]
    [ref] $IsRunning
  )    
  $startTime = Get-Date

  $IsRunning.Value = $false
  $exitCode = -1

  # Get rid of path, we only need the file name
  $process = Split-Path -Path $ProcessName -Leaf

  $cmd = "cmd /c tasklist /fo csv | FIND /I `"$process`""
  [ErrorCode] $err = RatRunProcess -RatClientScript $RatClientScript -Hostname $Hostname -Command $cmd -ExitCode ([ref] $exitCode)
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err }
  
  $endTime = Get-Date
  Write-Debug $($GLOBAL:DebugMessageET -f 'CheckIfProcessIsRunning', $exitCode, $($endTime - $startTime))

  if ($exitCode -eq 0) { $IsRunning.Value = $true }
  return [ErrorCode]::NO_ERROR
}

# ------------------------------------------------------------------------- #
# Stop process
# ------------------------------------------------------------------------- #
Function StopProcess()
{
  [CmdletBinding()]
  Param (
    # The RAT client script
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $RatClientScript,

    # The host name or ip address of the remote system
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $Hostname,

    # The process name
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $ProcessName,

    # Timeout in seconds
    [Parameter(Mandatory=$true)]
    [int] $TimeoutInSeconds,

    # Kill process
    [switch] $Force, 

    # Kill process after timeout
    [switch] $ForceAfterTimeout
  )    
  $startTime = Get-Date

  $par = @{RatClientScript = $RatClientScript;  Hostname = $Hostname}
  $to  = @{TimeoutInSeconds = $TimeoutInSeconds}

  # Get rid of path, we only need the file name
  $process = Split-Path -Path $ProcessName -Leaf

  $exitCode = -1
  if ($Force) { $forceflag = '/F' } else { $forceflag = '' }
 
  $cmd = "cmd /c taskkill $forceflag /im `"$Process`""
  $err = RatRunProcess @par @to -Command $cmd -ExitCode ([ref] $exitCode) -Privileged
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err }

  for($i = 0; $i -le $TimeoutInSeconds; $i++)
  {
    $isRunning = $false
    $err = CheckIfProcessIsRunning @par -ProcessName $process -IsRunning ([ref] $IsRunning)
    if ($isRunning)
    {
      Start-Sleep -Seconds 1
    }
    else
    {
      $endTime = Get-Date
      Write-Debug $($GLOBAL:DebugMessageET -f 'StopProcess', $exitCode, $($endTime - $startTime))
      return [ErrorCode]::NO_ERROR
    }
  }
  if ($ForceAfterTimeout)
  {
    return StopProcess @par @to -ProcessName $process -Force
  }

  WriteErrorMessage "The process $process did not stop within $TimeoutInSeconds s."
  return [ErrorCode]::PROCESS_NOT_STOPPED
}

# ------------------------------------------------------------------------- #
# Start process
# ------------------------------------------------------------------------- #
Function StartProcess()
{
  [CmdletBinding()]
  Param (
    # The RAT client script
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $RatClientScript,

    # The host name or ip address of the remote system
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $Hostname,

    # The executable (remote path)
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $RemoteExe,

    # The executable (local path)
    [Parameter(Mandatory=$true)]
    [ValidateNotNullOrEmpty()]
    [string] $LocalExe
  )
    
  $startTime = Get-Date

  $par = @{RatClientScript = $RatClientScript; Hostname = $Hostname; Timeout = 20}

  # Check if executable exists
  if (-not (Test-Path -Path $RemoteExe))
  {
    WriteErrorMessage "The executable '$RemoteExe' is missing."
    return [ErrorCode]::FILE_NOT_FOUND
  }

  # Prepare names for starting the process (weird syntax for start command, surround spaces with quotes)
  $path = Split-Path -Path $LocalExe -Parent
  $path = $path -replace ' ', '" "'
  $exe  = Split-Path -Path $LocalExe -Leaf
  $exe  = $exe -replace ' ', '" "'
  
  $exitCode = -1
  $cmd = "cmd /c start /d $path $path\$exe"
  $err = RatRunProcess @par -Command $cmd -ExitCode ([ref] $exitCode)
  if ($err -ne [ErrorCode]::NO_ERROR) { return $err }

  $endTime = Get-Date
  Write-Debug $($GLOBAL:DebugMessageET -f 'StartProcess', $exitCode, $($endTime - $startTime))

  if ($exitCode -ne 0)
  {
    return [ErrorCode]::PROCESS_NOT_STARTED
  }

  return [ErrorCode]::NO_ERROR
}
#endregion RAT Client calls

# ------------------------------------------------------------------------- #
# Write error message with headline
# ------------------------------------------------------------------------- #
# We need this function because Write-Error has a weird behaviour in classes/script blocks
# https://github.com/PowerShell/PowerShell/issues/5331
Function WriteErrorMessage
(
  [Parameter(Mandatory=$true, Position = 0)]
  [string] $Message
)
{
  Write-Host ""
  Write-Host $Headline -ForegroundColor Red
  Write-Host $Message  -ForegroundColor Red
  Write-Host ""
  Write-Host $MyInvocation.PositionMessage -ForegroundColor Red
  Write-Host $Headline -ForegroundColor Red
}

# ------------------------------------------------------------------------- #
# Write message with headline
# ------------------------------------------------------------------------- #
Function WriteMessage
(
  [Parameter(Mandatory=$true, Position = 0)]
  [string] $Message
)
{
  Write-Host ""
  Write-Host $Headline
  Write-Host $Message
  Write-Host $Headline
}

# ------------------------------------------------------------------------- #
# Wait for key pressed (only for debugging !!!)
# ------------------------------------------------------------------------- #
Function WaitForKey()
{
  Write-Host -NoNewLine 'Press any key to continue...';
  $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown');
  Write-Host
}

