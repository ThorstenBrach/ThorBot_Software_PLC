# ------------------------------------------------------------------------- #
#                                                                           #
#    Copyright (c) 2025 Robert Bosch Manufacturing Solutions GmbH           #
#    All rights reserved.                                                   #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Filename      :   DeployStdCxa.ps1                                     #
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
#    - V1.00  06.05.2025 - tah7si                                           #
#      initial version                                                      #
#                                                                           #
# ------------------------------------------------------------------------- #

# Set debug and verbose flag according to environment variables
#if ($env:OCPENV_DEPLOY_POWERSHELL_VERBOSE -eq '1') { $VerbosePreference = 'Continue'}
#if ($env:OCPENV_DEPLOY_POWERSHELL_DEBUG   -eq '1') { $DebugPreference = 'Continue'}

# deploy LLS - must be first, the following applications may depend on it
& .\DeployLicServerStdCxa.ps1 
if ($LASTEXITCODE -ge 1) { exit $LASTEXITCODE }

# deploy Event Recorder
& .\DeployEventRecorderStdCxa.ps1 
if ($LASTEXITCODE -ge 1) { exit $LASTEXITCODE }

# deploy DataSetAccess
& .\DeployDataSetAccessStdCxa.ps1 
if ($LASTEXITCODE -ge 1) { exit $LASTEXITCODE }

exit 0
