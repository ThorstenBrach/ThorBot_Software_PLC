#* ------------------------------------------------------------------------- *
#*                                                                           *
#*    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                *
#*                                                                           *
#* ------------------------------------------------------------------------- *
#*                                                                           *
#*    Filename      :   Bosch.Nexeed.Automation.RAT.Client.ps1               *
#*    Project       :   Nexeed Automation Control plus script                *
#*    Date          :   28.10.2020                                           *
#*    Version       :   V1.00                                                *
#*    Author        :   car2fe                                               *
#*                                                                           *
#* ------------------------------------------------------------------------- *
#*                                                                           *
#*    Short description                                                      *
#*    - Powershell wrapper for Bosch.Nexeed.Automation.RAT.Client.Net.dll    *
#*                                                                           *
#* ------------------------------------------------------------------------- *
#*                                                                           *
#*    Moduleversions                                                         *
#*    - V1.00  28.10.2020 - car2fe                                           *
#*      initial revision                                                     *
#*                                                                           *
#* ------------------------------------------------------------------------- *

#* ------------------------------------------------------------------------- *
#* Runs a process on the target system
#* ------------------------------------------------------------------------- */
Function Run-ProcessNxaRat
{
  [CmdletBinding()]
  Param (
  # The host name or ip address of the remote system
  [Parameter(Mandatory=$true)]
  [ValidateNotNullOrEmpty()]
  [string] $Hostname,

  # The timeout for establishing the connection in seconds.
  [int] $ConnectTimeout = 90,

  # The show window flag. If true, the window is visible.
  [switch] $ShowWindow = $false,

  # The privileges for the execution of the process.
  # If true, the process will be started with system privileges.
  # If false, the process will be started with the privileges of the active logged on user.
  [Parameter(Mandatory=$true)]
  [switch] $Privileged,

  # The timeout in milliseconds for executing the command.
  [Parameter(Mandatory=$true)]
  [int] $CommandTimeout,

  # The command to start the process.
  [Parameter(Mandatory=$true)]
  [ValidateNotNullOrEmpty()]
  [string] $Command
)

  # Add types of the .NET DLL
  Add-Type -Path .\Bosch.Nexeed.Automation.RAT.Client.Net.dll

  # Create the handler
  $rh = New-Object Nexeed.Automation.RAT.Client.RatHandler($Hostname)
  $rh.ApplicationName = 'ControlPlusStudio(RAT)'
  $rh.ConnectTimeout  = $ConnectTimeout

  # Create and setup run process parameters
  $rpp = New-Object Nexeed.Automation.RAT.Client.NxRatRunProcessParams
  $rpp.Priority  = [Nexeed.Automation.RAT.Client.PriorityClass]::NORMAL_PRIORITY_CLASS
  $rpp.CommandTimeout = $CommandTimeout
  $rpp.Command        = $Command
  if ($true -eq $ShowWindow) { $rpp.SwFlags = [Nexeed.Automation.RAT.Client.SwShow]::SW_SHOW } else { $rpp.SwFlags = [Nexeed.Automation.RAT.Client.SwShow]::SW_HIDE }
  if ($true -eq $Privileged) { $rpp.LogonType = [Nexeed.Automation.RAT.Client.LogonType]::Privileged } else { $rpp.LogonType      = [Nexeed.Automation.RAT.Client.LogonType]::Active }

  # Dump parameters
  Write-Verbose "Hostname           : $Hostname"
  Write-Verbose "ConnectTimeout (s) : $ConnectTimeout"
  Write-Verbose "ApplicationName    : $($rh.ApplicationName)"
  Write-Verbose "Priority           : $($rpp.Priority)"
  Write-Verbose "CommandTimeout (ms): $($rpp.CommandTimeout)"
  Write-Verbose "SwFlags            : $($rpp.SwFlags)"
  Write-Verbose "LogonType          : $($rpp.LogonType)"
  Write-Verbose "Command            : $($rpp.Command)"

  [long] $exitCode = 0
  [bool] $success = $rh.RunProcess($rpp, ([ref] $exitCode))
  if ($success -eq $true)
  {
    Write-Verbose "Success - exitcode : $exitCode"

    # Issue warnings if certificates are about to expire
    if ($rh.ServerCertificateLifetimeInDays -le 30) {Write-Warning "The server certificate expires in $($rh.ServerCertificateLifetimeInDays) days"}
    if ($rh.ClientCertificateLifetimeInDays -le 30) {Write-Warning "The client certificate expires in $($rh.ClientCertificateLifetimeInDays) days"}

    # prepare return value
    return [PSCustomObject]@{
      ExitCode = $exitCode
      ServerCertificateLifetimeInDays = $rh.ServerCertificateLifetimeInDays
      ClientCertificateLifetimeInDays = $rh.ClientCertificateLifetimeInDays}
  }
  else
  {
    Write-Verbose "Failed - exitcode  : $exitCode"

    $lastErr = $rh.LastError
    [string] $error = "$($lastErr.ErrString)`r`nError location : $($lastErr.ErrLocation)`r`nError number   : $($lastErr.ErrNo)"
    Write-Error $error
  }
}

#* ------------------------------------------------------------------------- *
#* Reads environment from target system
#* ------------------------------------------------------------------------- */
Function Get-EnvironmentNxaRat
{
  [CmdletBinding()]
  Param (
  # The host name or ip address of the remote system
  [Parameter(Mandatory=$true)]
  [ValidateNotNullOrEmpty()]
  [string] $Hostname,

  # The timeout for establishing the connection in seconds.
  [int] $ConnectTimeout = 90,

  # The filter for the environment variables
  # If set, output will contain all environment variables that start with filter string
  [string] $Filter = ''
)

  # Add types of the .NET DLL
  Add-Type -Path .\Bosch.Nexeed.Automation.RAT.Client.Net.dll

  # Create the handler
  $rh = New-Object Nexeed.Automation.RAT.Client.RatHandler($Hostname)
  $rh.ApplicationName = 'ControlPlusStudio(RAT)'
  $rh.ConnectTimeout  = $ConnectTimeout

  # Dump parameters
  Write-Verbose "Hostname           : $Hostname"
  Write-Verbose "ConnectTimeout (s) : $ConnectTimeout"
  Write-Verbose "Filter             : $Filter"

  [string[]] $envVars = @()
  [bool] $success = $rh.GetEnvironment($Filter, [ref] $envVars)
  if ($success -eq $true)
  {
    Write-Verbose "Success - $($EnvVars.Count) variables read"

    # Issue warnings if certificates are about to expire
    if ($rh.ServerCertificateLifetimeInDays -le 30) {Write-Warning "The server certificate expires in $($rh.ServerCertificateLifetimeInDays) days"}
    if ($rh.ClientCertificateLifetimeInDays -le 30) {Write-Warning "The client certificate expires in $($rh.ClientCertificateLifetimeInDays) days"}

    # prepare return value
    $hashTable = @{}
    foreach ($envVar in $envVars)
    {
      $split = $envVar.Split('=')
      $hashTable.Add($split[0], $split[1])
    }
    return [PSCustomObject]@{
      EnvVars = $hashTable
      ServerCertificateLifetimeInDays = $rh.ServerCertificateLifetimeInDays
      ClientCertificateLifetimeInDays = $rh.ClientCertificateLifetimeInDays}
  }
  else
  {
    Write-Verbose 'Failed'

    $lastErr = $rh.LastError
    [string] $error = "$($lastErr.ErrString)`r`nError location : $($lastErr.ErrLocation)`r`nError number   : $($lastErr.ErrNo)"
    Write-Error $error
  }
}

#* ------------------------------------------------------------------------- *
#* Reads a file environment from target system
#* ------------------------------------------------------------------------- */
Function Get-FileNxaRat
{
  [CmdletBinding()]
  Param (
  # The host name or ip address of the remote system
  [Parameter(Mandatory=$true)]
  [ValidateNotNullOrEmpty()]
  [string] $Hostname,

  # The timeout for establishing the connection in seconds.
  [int] $ConnectTimeout = 90,

  # The filename for the file to read
  [Parameter(Mandatory=$true)]
  [ValidateNotNullOrEmpty()]
  [string] $Filename
)

  # Add types of the .NET DLL
  Add-Type -Path .\Bosch.Nexeed.Automation.RAT.Client.Net.dll

  # Create the handler
  $rh = New-Object Nexeed.Automation.RAT.Client.RatHandler($Hostname)
  $rh.ApplicationName = 'ControlPlusStudio(RAT)'
  $rh.ConnectTimeout  = $ConnectTimeout

  # Dump parameters
  Write-Verbose "Hostname           : $Hostname"
  Write-Verbose "ConnectTimeout (s) : $ConnectTimeout"
  Write-Verbose "Filename           : $Filename"

  [byte[]] $fileContent = @()
  [bool] $success = $rh.GetFile($Filename, [ref] $fileContent)
  if ($success -eq $true)
  {
    Write-Verbose "Success - $($fileContent.Count) bytes read"

    # Issue warnings if certificates are about to expire
    if ($rh.ServerCertificateLifetimeInDays -le 30) {Write-Warning "The server certificate expires in $($rh.ServerCertificateLifetimeInDays) days"}
    if ($rh.ClientCertificateLifetimeInDays -le 30) {Write-Warning "The client certificate expires in $($rh.ClientCertificateLifetimeInDays) days"}

    # prepare return value
    return [PSCustomObject]@{
      FileContent = $fileContent
      ServerCertificateLifetimeInDays = $rh.ServerCertificateLifetimeInDays
      ClientCertificateLifetimeInDays = $rh.ClientCertificateLifetimeInDays}
  }
  else
  {
    Write-Verbose 'Failed'

    $lastErr = $rh.LastError
    [string] $error = "$($lastErr.ErrString)`r`nError location : $($lastErr.ErrLocation)`r`nError number   : $($lastErr.ErrNo)"
    Write-Error $error
  }
}
