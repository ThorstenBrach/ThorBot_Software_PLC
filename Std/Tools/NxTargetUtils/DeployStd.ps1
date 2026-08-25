# ------------------------------------------------------------------------- #
#                                                                           #
#    Copyright (c) 2025 Robert Bosch Manufacturing Solutions GmbH           #
#    All rights reserved.                                                   #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Filename      :   DeployStd.ps1                                        #
#    Project       :   Nexeed Automation Control plus                       #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Short description                                                      #
#    - Deploys standard components to target system                         #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Moduleversions                                                         #
#    - V1.00  10.01.2025 - car2fe                                           #
#      initial version                                                      #
#                                                                           #
# ------------------------------------------------------------------------- #

[cmdletbinding()]
Param(
  # Remove component(s)
  [switch] $Remove
)

# Set debug and verbose flag according to environment variables
if ($env:OCPENV_DEPLOY_POWERSHELL_VERBOSE -eq '1') { $VerbosePreference = 'Continue'}
if ($env:OCPENV_DEPLOY_POWERSHELL_DEBUG   -eq '1') { $DebugPreference = 'Continue'}

# deploy/remove LLS - must be first, the following applications may depend on it
& .\DeployLicServerStd.ps1 -Remove:$Remove
if ($LASTEXITCODE -ge 1) { exit $LASTEXITCODE }

# deploy/remove QCD
& .\DeployQcdStd.ps1 -Remove:$Remove
if ($LASTEXITCODE -ge 1) { exit $LASTEXITCODE }

# deploy/remove HMI
& .\DeployHmiStd.ps1 -Remove:$Remove
if ($LASTEXITCODE -ge 1) { exit $LASTEXITCODE }

# deploy/remove Event Recorder
& .\DeployEventRecorderStd.ps1 -Remove:$Remove
if ($LASTEXITCODE -ge 1) { exit $LASTEXITCODE }

# deploy/remove DataSetAccess
& .\DeployDataSetAccessStd.ps1 -Remove:$Remove
if ($LASTEXITCODE -ge 1) { exit $LASTEXITCODE }

# deploy SecurityManager
# removal is not executed because security manager is preinstalled, this would lead to a problem if security manager runtime is not present in project
if (-not $Remove)
{
  & .\DeploySecurityManagerStd.ps1
  if ($LASTEXITCODE -ge 1) { exit $LASTEXITCODE }
}

# deploy/remove CycleTimeAssist
& .\DeployCtaStd.ps1 -Remove:$Remove
if ($LASTEXITCODE -ge 1) { exit $LASTEXITCODE }

# deploy/remove PartCounter
& .\DeployPartCounterStd.ps1 -Remove:$Remove
if ($LASTEXITCODE -ge 1) { exit $LASTEXITCODE }

# deploy/remove ShiftManager
& .\DeployShiftManagerStd.ps1 -Remove:$Remove
if ($LASTEXITCODE -ge 1) { exit $LASTEXITCODE }

# deploy/remove ConditionMonitoring
& .\DeployConditionMonitoringStd.ps1 -Remove:$Remove
if ($LASTEXITCODE -ge 1) { exit $LASTEXITCODE }

# deploy/remove MachineHub
& .\DeployMachineHubStd.ps1 -Remove:$Remove
if ($LASTEXITCODE -ge 1) { exit $LASTEXITCODE }

# Remove generic runtimes
if ($remove)
{
  $nxgrdPath = [System.IO.Path]::GetFullPath("$($env:OCPENV_CONNECT_BaseDir)\..\..\Std\Runtimes")
  if (Test-Path -Path $nxgrdPath)
  {
    # Get all powershell deploy scripts
    [Array] $deployScripts = Get-ChildItem -Path $nxgrdPath -Include 'Deploy*.ps1' -Recurse -Depth 1
    foreach ($ds in $deployScripts)
    {
      # (Simple) check if it's a deploy script
      $content = Get-Content -Path $ds -Raw
      if ($content -match '\s+\[switch\]\s+\$Remove\s+')
      {
        & $ds -Remove
        if ($LASTEXITCODE -ge 1) { exit $LASTEXITCODE }      
      }
    }
  }
}

exit 0
