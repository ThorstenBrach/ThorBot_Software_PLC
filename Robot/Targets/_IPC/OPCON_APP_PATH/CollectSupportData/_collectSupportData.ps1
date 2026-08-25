# ------------------------------------------------------------------------- #
#                                                                           #
#    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                #
#    All rights reserved.                                                   #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Filename      :   _collectSupportData.ps1                              #
#    Project       :   Nexeed Automation Control plus                       #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Short description                                                      #
#    - Common definitions for collecting support data                       #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Moduleversions                                                         #
#    - V1.00  01.12.2023 - car2fe                                           #
#      initial version                                                      #
#                                                                           #
# ------------------------------------------------------------------------- #

# ------------------------------------------------------------------------- #
# error codes 
# ------------------------------------------------------------------------- #
Enum ErrorCode
{
  # no error, success
  NO_ERROR = 0

  # component is not installed
  COMPONENT_NOT_INSTALLED = 20000

  # a required path is missing
  PATH_MISSING = 20001

  # directory cannot be created/cleaned up
  DIRECTORY_ERROR = 20002

  # unknown error
  UNKNOWN_ERROR = 20099
}

# ------------------------------------------------------------------------- #
# Script execution information
# ------------------------------------------------------------------------- #
class ScriptExecutionInformation
{
  # The name of the script
  [string] $FullName

  # The name of the script
  [string] $Name

  # Execution time
  [TimeSpan] $ExecutionTime

  # The exit code
  [System.Int32] $ExitCode = [System.Int32][ErrorCode]::UNKNOWN_ERROR
}

# ------------------------------------------------------------------------- #
# Creates an empty directory
# ------------------------------------------------------------------------- #
Function CreateEmptyDirectory()
{
  Param
  (
    # The directory to create or cleanup
    [Parameter(Mandatory=$true)]
    [string] $Path
  )
 
  try 
  {
    if (Test-Path $Path)
    {
      Write-Verbose "Directory '$Path' exists - cleaning up"
      Remove-Item -Path $($Path + '\*') -Recurse -Force -ErrorAction Stop
    }
    else
    {
      Write-Verbose "Directory '$Path' does not exist - create it"
      $null = New-Item $Path -ItemType 'Directory' -Force
    }
    return [ErrorCode]::NO_ERROR
  }

  catch
  {
    ErrorMessage -Message $_
    return [ErrorCode]::DIRECTORY_ERROR
  }
}

# ------------------------------------------------------------------------- #
# Issue error message
# ------------------------------------------------------------------------- #
Function ErrorMessage()
{
  Param
  (
    # The message
    [Parameter(Mandatory=$true)]
    [string] $Message
  )
  
  Write-Host "*******************************************" -ForegroundColor Red
  Write-Host "$Message"                                    -ForegroundColor Red
  Write-Host "*******************************************" -ForegroundColor Red
  Start-Sleep -Seconds 2
}


# ------------------------------------------------------------------------- #
# Get component name from scriptName
# ------------------------------------------------------------------------- #
Function GetComponentNameFromScriptName()
{
  Param
  (
    # The script name
    [Parameter(Mandatory=$true)]
    [string] $ScriptName
  )
  return [string]  $ScriptName | Select-String -Pattern 'CollectSupportData.(.+)\.ps1' | ForEach-Object {$_.Matches.Groups[1].Value}
}


# ------------------------------------------------------------------------- #
# Create file version info
# ------------------------------------------------------------------------- #
Function CreateFileVersionInfo()
{
  Param
  (
    # The source directory
    [Parameter(Mandatory=$true)]
    [string] $Source,

    # Output path
    [Parameter(Mandatory=$True)]
    [string] $OutputPath,

    # Include wildcard
    [string[]] $Include = @('*.Exe','*.Dll')
  )

  $outputFile = Join-Path -Path $OutputPath -ChildPath 'FileVersions.Csv'
  
  [System.Diagnostics.FileVersionInfo[]] $versions = @()
  $binaries = Get-ChildItem -Path $Source -Include $Include -Recurse -ErrorAction SilentlyContinue
  foreach($binary In  $binaries)
  {
    $version = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($binary)
    if ($null -ne $version) { $versions  += $version }
  }

  # Create csv file
  $properties = "FileName","FileVersionRaw","ProductVersionRaw","FileVersion","ProductVersion","FileDescription","InternalName","IsDebug","IsPatched","IsPrivateBuild","PrivateBuild","IsPreRelease","IsSpecialBuild","SpecialBuild","OriginalFilename","ProductName","CompanyName"
  $versions |
    Select-Object -Property $properties  |
      ForEach-Object { $_.Filename = $_.Filename.Replace($($Source + '\'), ''); $_ } | # only relative filenames !!!!!
        Export-Csv -Path $outputFile -NoTypeInformation -Encoding UTF8

  # Create txt file
  $outputFile = $outputFile -replace '.csv', '.txt'
  $properties = "FileName","FileVersionRaw","ProductVersionRaw","FileVersion","ProductVersion"
  $versions |
    Select-Object -Property $properties  |
      ForEach-Object { $_.Filename = $_.Filename.Replace($($Source + '\'), ''); $_ } | # only relative filenames !!!!!
        Format-Table -AutoSize |
          Out-File -FilePath $outputFile -Encoding UTF8 -Width 512
}
