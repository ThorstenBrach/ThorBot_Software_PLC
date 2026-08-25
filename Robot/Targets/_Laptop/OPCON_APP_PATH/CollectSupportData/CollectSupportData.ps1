# ------------------------------------------------------------------------- #
#                                                                           #
#    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                #
#    All rights reserved.                                                   #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Filename      :   CollectSupportData.ps1                               #
#    Project       :   Nexeed Automation Control plus                       #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Short description                                                      #
#    - Collects support data                                                #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Moduleversions                                                         #
#    - V1.10  23.02.2024 - car2fe                                           #
#      added control type to output filename                                #
#    - V1.00  01.12.2023 - car2fe                                           #
#      initial version                                                      #
#                                                                           #
# ------------------------------------------------------------------------- #
[cmdletbinding()]
Param(
)

#Requires -Version 5.1
Set-StrictMode -Version Latest

# Include common definitions
. $PSScriptRoot\_collectSupportData.ps1

$startDate = Get-Date

# Check if %OPCON_DATA_PATH% exists (has to exist on every target system)
$OutputPath = $Env:OPCON_DATA_PATH
if (-not (Test-Path -Path $OutputPath))
{ 
  $msg = "Cannot find output path '$OutputPath'"
  ErrorMessage -Message $msg
  exit [System.Int32] [ErrorCode]::PATH_MISSING
}

# Create directory for output files in %OPCON_DATA_PATH%
[string] $date = $startDate.ToString('yyyy-MM-dd_HH_mm_ss')

[string] $control = $Env:OPCON_CONTROL_TYPE
$control = $control.Replace('.', '_')

$uniqueSubPath = "$($date)_$($control)_systemreport"
$collectPath = Join-Path -Path $OutputPath -ChildPath $uniqueSubPath
[ErrorCode] $err = CreateEmptyDirectory -Path $collectPath
if ($err -ne [ErrorCode]::NO_ERROR) {exit [System.Int32] $err}

# ------------------------------------------------------------------------- #
# Run all collector scripts
# ------------------------------------------------------------------------- #
[ScriptExecutionInformation[]] $execInfos = @()
$scripts = Get-ChildItem -Path $PSScriptRoot -Include 'CollectSupportData.*.ps1' -Recurse -Depth 1
foreach ($script in $scripts)
{
  [ScriptExecutionInformation] $ei = [ScriptExecutionInformation]::new()
  $ei.FullName = $script.FullName
  $ei.Name = $script.Name
  $start = $(Get-Date)
  
  Write-Host "Collecting support data '$(GetComponentNameFromScriptName -ScriptName  $script.Name)' ..."
  &$script -OutputPath $collectPath

  $ei.ExecutionTime = New-TimeSpan -Start $Start -End $(Get-Date)
  $ei.ExitCode = $LASTEXITCODE
  $execInfos += $ei
}

# Write summary
$summary = Join-Path -Path $collectPath -ChildPath 'Summary.txt'
$execInfos | Select-Object Name, ExitCode, ExecutionTime | Format-Table -AutoSize | Out-File -FilePath $summary

# Append date to summary
$endDate = Get-Date
Add-Content -Path $summary -Value "Start local time : $($startDate.ToString('yyyy-MM-dd HH:mm:ss'))"
Add-Content -Path $summary -Value "Start UTC time   : $($startDate.ToUniversalTime().ToString('yyyy-MM-dd HH:mm:ss'))"
Add-Content -Path $summary -Value "End   local time : $($endDate.ToString('yyyy-MM-dd HH:mm:ss'))"
Add-Content -Path $summary -Value "End   UTC time   : $($endDate.ToUniversalTime().ToString('yyyy-MM-dd HH:mm:ss'))"
Add-Content -Path $summary -Value ""
Add-Content -Path $summary -Value "Control    : '$env:OPCON_CONTROL_MANUFACTURER' '$env:OPCON_CONTROL_TYPE' '$env:OPCON_CONTROL_SUBTYPE'"

# Save the stuff in archive
$archiveFile = Join-Path -Path $OutputPath -ChildPath $($uniqueSubPath + '.zip')
Write-Host "Archive support data in '$archiveFile' ..."
Compress-Archive -Path $($collectPath + '\*') -DestinationPath $archiveFile

# Cleanup
Write-Host "Cleaning up ..."
[ErrorCode] $err = CreateEmptyDirectory -Path $collectPath
if ($err -ne [ErrorCode]::NO_ERROR) {exit [System.Int32] $err}
Remove-Item -Path $collectPath -Force

exit [System.Int32][ErrorCode]::NO_ERROR
