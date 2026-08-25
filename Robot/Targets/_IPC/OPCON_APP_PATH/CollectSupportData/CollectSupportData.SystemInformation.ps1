# ------------------------------------------------------------------------- #
#                                                                           #
#    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                #
#    All rights reserved.                                                   #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Filename      :   CollectSupportData.SystemInformation                 #
#    Project       :   Nexeed Automation Control plus                       #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Short description                                                      #
#    - Collects support data system information                             #
#      - Master setup logfiles                                              #
#      - Master system configuration files                                  #
#      - Application event log                                              #
#      - System      event log                                              #
#      - Security    event log  (requires admin privileges)                 #
#      - System information     (requires admin privileges)                 #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Moduleversions                                                         #
#    - V1.10  29.02.2024 - car2fe                                           #
#      save registry settings as txt file                                   #
#      added setup event log                                                #
#    - V1.00  01.12.2023 - car2fe                                           #
#      initial version                                                      #
#                                                                           #
# ------------------------------------------------------------------------- #
[cmdletbinding()]
Param(
  [Parameter(Mandatory=$True)]
  [string] $OutputPath

)

#Requires -Version 5.1
Set-StrictMode -Version Latest


# Get component name from script name
$Component = GetComponentNameFromScriptName -ScriptName $myInvocation.MyCommand.Name

Write-Verbose ""
Write-Verbose "******************************************"
Write-Verbose "*** Begin $Component"
Write-Verbose "******************************************"


# Create directory for output files
$OutputPath = Join-Path -Path $OutputPath -ChildPath $Component
[ErrorCode] $err = CreateEmptyDirectory -Path $OutputPath
if ($err -ne [ErrorCode]::NO_ERROR) {exit [System.Int32] $err}

Write-Verbose "$Component output path : '$OutputPath'"

# Copy the master setup log files
$sourcePath = Join-Path -Path $env:OPCON_APP_PATH -ChildPath 'Logs'
$outputPathTmp = Join-Path -Path $OutputPath -ChildPath 'Logs'
if (Test-Path -Path $sourcePath)
{
  &robocopy $SourcePath $outputPathTmp *.log /s | Out-Null
}

# Copy the master system configuration files
$sourcePath = Join-Path -Path $env:OPCON_APP_PATH -ChildPath 'SystemConfig'
$outputPathTmp = Join-Path -Path $OutputPath -ChildPath 'SystemConfig'
if (Test-Path -Path $sourcePath)
{
  &robocopy $SourcePath $outputPathTmp *.txt /xf default.* /s | Out-Null
}

# Export event logs
&wevtutil export-log Application $($OutputPath + '\Application.evtx')
&wevtutil export-log Security    $($OutputPath + '\Security.evtx')
&wevtutil export-log System      $($OutputPath + '\System.evtx')
&wevtutil export-log Setup       $($OutputPath + '\Setup.evtx')

# SystemInformation
$outputFile = Join-Path -Path $OutputPath -ChildPath 'SystemInformation.nfo'
$msinfocmd = (Get-Command msinfo32.exe).Path
$msinfoarg = "/nfo $outputFile /categories +all"
Start-Process -FilePath $msinfocmd -ArgumentList $msinfoarg -Wait

# Registry hardware
&reg export HKLM\HARDWARE\DESCRIPTION\System $($OutputPath + '\System.txt')

Write-Verbose "******************************************"
Write-Verbose "*** End $Component"
Write-Verbose "******************************************"
Write-Verbose ""

exit [System.Int32][ErrorCode]::NO_ERROR


