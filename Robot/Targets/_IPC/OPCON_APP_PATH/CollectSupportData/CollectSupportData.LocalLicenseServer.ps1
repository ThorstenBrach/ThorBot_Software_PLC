# ------------------------------------------------------------------------- #
#                                                                           #
#    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                #
#    All rights reserved.                                                   #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Filename      :   CollectSupportData.LocalLicenseServer.ps1            #
#    Project       :   Nexeed Automation Control plus                       #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Short description                                                      #
#    - Collects support data LocalLicenseServer                             #
#      - File versions                                                      #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Moduleversions                                                         #
#    - V1.10  22.02.2024 - car2fe                                           #
#      added license files                                                  #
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

# Get/check source path (%OPCON_APP_PATH%\EventRecorder)
$SourcePath = Join-Path -Path $Env:OPCON_APP_PATH -ChildPath 'LLS'
if (-not (Test-Path -Path $SourcePath))
{ 
  Write-Verbose "*** $Component is not installed *********************"
  exit ([System.Int32] [ErrorCode]::COMPONENT_NOT_INSTALLED)
}

# Create directory for output files
$OutputPath = Join-Path -Path $OutputPath -ChildPath $Component
[ErrorCode] $err = CreateEmptyDirectory -Path $OutputPath
if ($err -ne [ErrorCode]::NO_ERROR) {exit [System.Int32] $err}

Write-Verbose "$Component output path : '$OutputPath'"

# Create file version info file
CreateFileVersionInfo -Source $SourcePath -OutputPath $OutputPath

# Copy the trusted storage
# We use robocopy because it keeps the directory structure
$SourcePath = Join-Path -Path $Env:OPCON_LIC_PATH -ChildPath '\Licenses'
&robocopy $SourcePath $($OutputPath + '\Licenses') /a-:H /s | Out-Null

Write-Verbose "******************************************"
Write-Verbose "*** End $Component"
Write-Verbose "******************************************"
Write-Verbose ""

exit [System.Int32][ErrorCode]::NO_ERROR



