# ------------------------------------------------------------------------- #
#                                                                           #
#    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                #
#    All rights reserved.                                                   #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Filename      :   CollectSupportData_CXA.ps1                           #
#    Project       :   Nexeed Automation Control plus                       #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Short description                                                      #
#    - Collects support data from ctrlX system (tested with coreX3/X7 V1.2) #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Moduleversions                                                         #
#    - V1.10  28.02.2024 - car2fe                                           #
#      added control type to output filename                                #
#    - V1.00  07.02.2024 - car2fe                                           #
#      initial version                                                      #
#                                                                           #
# ------------------------------------------------------------------------- #
[cmdletbinding()]
Param(
  [Parameter(Mandatory=$True)]
  [string] $Hostname,

  [Parameter(Mandatory=$True)]
  [string] $Username,

  [Parameter(Mandatory=$True)]
  [string] $Passwrd,

  [Parameter(Mandatory=$True)]
  [string] $OutputPath,

  [int] $Port = 443,

  [int] $TimeoutSec = 5
)

# Force powershell/websocket to accept invalid certificates from coreX
add-type @"
    using System.Net;
    using System.Security.Cryptography.X509Certificates;
    public class TrustAllCertsPolicy : ICertificatePolicy {
        public bool CheckValidationResult(
            ServicePoint srvPoint, X509Certificate certificate,
            WebRequest request, int certificateProblem) {
            return true;
        }
    }
"@
[System.Net.ServicePointManager]::CertificatePolicy = New-Object TrustAllCertsPolicy

# we need the username without hostname in it
$Username = $Username.Replace("$Hostname\", '')

# Force powershell/websocket to bypass proxy
$Proxy=New-object System.Net.WebProxy
$WebSession=new-object Microsoft.PowerShell.Commands.WebRequestSession
$WebSession.Proxy=$Proxy

# Create request body for bearer authentication
$bearerBody = New-Object "System.Collections.Generic.Dictionary[[String],[String]]"
$bearerBody.Add("name", $Username)
$bearerBody.Add("password", $Passwrd)

$taskBody = [ordered]@{
  action     ='report';
  parameters = [ordered]@{
    logbookLastHours = 720; # 30 days
    logbookLevel     = 'debug';
    createOptions    = '{"$format":"zip","$content":"files","configurations":{"active":{"$content":"items"},"archive":{"$content":"none"}},"packageManagement":{"$content":"items"}}';
    components       = [ordered]@{
      logbook = 'include';
      snapd   = 'include'
    }
  }
} | ConvertTo-Json

try
{
  # Check if target system is reachable
  Write-Host 'Checking if target system is reachable ...' -NoNewline 
  $ping = Test-Connection -ComputerName $Hostname -Count 1 -Quiet
  if ($false -eq $ping)
  {
    Write-Host ''
    Write-Host "*******************************************************************************" -ForegroundColor Red
    Write-Host "$Hostname not reachable - Please check IP address or hostname"                   -ForegroundColor Red
    Write-Host "*******************************************************************************" -ForegroundColor Red
    exit 1
  }
  Write-Host ' OK' -ForegroundColor Green

  # Create authorisation token
  Write-Host 'Create authorisation token ...' -NoNewline 
  $uri = "https://$($Hostname):$($Port)/identity-manager/api/v2/auth/token"
  $method = 'POST'
  $respToken = Invoke-RestMethod -Uri $uri -Method $method -ContentType 'application/json' -Body $($bearerBody | ConvertTo-Json) -WebSession $WebSession -TimeoutSec $TimeoutSec -ErrorAction Stop
  $authHeader = New-Object "System.Collections.Generic.Dictionary[[String],[String]]"
  $authHeader.Add("Authorization", "$($respToken.token_type) $($respToken.access_token)")
  Write-Host ' OK' -ForegroundColor Green

  # Read type plate
  Write-Host 'Reading type plate ...' -NoNewline 
  $uri = "https://$($Hostname):$($Port)/system/api/v1/typeplate"
  $method = 'GET'
  $respTypePlate = Invoke-RestMethod -Uri $uri -Method $method -WebSession $WebSession -TimeoutSec $TimeoutSec -ErrorAction Stop
  Write-Host ' OK' -ForegroundColor Green
  Write-Host "Connected with $($respTypePlate.typeCode) serialNo $($respTypePlate.serialNumber)"
  
  # Get control type from type code
  $controlType = ''
  if ($respTypePlate.typeCode -match '(\w+-\w+-\w+).+')
  {
    $controlType = $Matches[1]
  }
  
  # Create system report
  Write-Host 'Start creating system report ...' -NoNewline 
  $startTime = Get-Date
  $uri = "https://$($Hostname):$($Port)/system/api/v1/tasks"
  $method = 'POST'
  $respCreateTask = Invoke-RestMethod -Uri $uri -Method $method -Headers $authHeader -Body $taskBody -WebSession $WebSession -TimeoutSec $TimeoutSec -ErrorAction Stop
  if ($respCreateTask.state -eq 'pending')
  {
    Write-Host ' OK' -ForegroundColor Green

    Write-Host 'Waiting for system report created ' -NoNewline 
    $uriPoll = $uri + "/$($respCreateTask.Id)"
    $method = 'GET'
    do 
    {
      # Poll for task finished
      $respPollTask = Invoke-RestMethod -Uri $uriPoll -Method $method -Headers $authHeader -WebSession $WebSession -TimeoutSec $TimeoutSec -ErrorAction Stop
      Write-Host '.' -NoNewline 
      if ($respPollTask.state -eq 'running') { Start-Sleep -Seconds 5 }
    } While ( ($respPollTask.state -ne 'done') -and ($respPollTask.state -ne 'failed') )
    $endTime = Get-Date
    Write-Host ' OK' -ForegroundColor Green
    Write-Host "System report $($respPollTask.properties.file) created in $(($endTime - $startTime).ToString('hh\:mm\:ss'))"

    # Create output directory
    if (-not $(Test-Path -Path $OutputPath)) { $null = New-Item $OutputPath -ItemType "Directory" -Force }
    $outputFile = Join-Path -Path $OutputPath -ChildPath $respPollTask.properties.file

    # Download system report
    $uri = "https://$($Hostname):$($Port)/system/api/v1/reports" + "/$($respPollTask.properties.file)"
    $method = 'GET'
    Write-Host 'Downloading system report ...' -NoNewline 
    Invoke-RestMethod -Uri $uri -Method $method -Headers $authHeader -WebSession $WebSession -OutFile $outputFile -TimeoutSec $TimeoutSec -ErrorAction Stop
    Write-Host ' OK' -ForegroundColor Green
    if (-not [String]::IsNullOrEmpty($controlType))
    {
      $outputFileNew = $outputFile.Replace('_systemreport', "_$($controltype)_systemreport")
      Rename-Item -Path $outputFile -NewName $outputFileNew
      Write-Host "System report renamed and saved in $($outputFileNew)"
    }
    else
    {
      Write-Host "System report saved in $($outputFile)"
    }
    
    
    # Cleanup 
    try
    {
      Invoke-RestMethod -Uri $uriPoll -Method 'DELETE' -Headers $authHeader -WebSession $WebSession -TimeoutSec $TimeoutSec -ErrorAction Stop
    }
    catch {} 
  }
}

catch [System.Net.WebException]
{
  Write-Host ''
  switch -Wildcard ($_.ErrorDetails.Message)
  {
    '*Authentication failed*'
    {
      Write-Host "*******************************************************************************" -ForegroundColor Red
      Write-Host "Authentication on $Hostname failed - Please check username and/or password"      -ForegroundColor Red
      Write-Host "*******************************************************************************" -ForegroundColor Red
      exit 1
    }
  }
  Write-Host "*******************************************************************************" -ForegroundColor Red
  Write-Host $_.Exception.Message                                                              -ForegroundColor Red
  Write-Host "Method '$method' URI '$uri'"                                                     -ForegroundColor Red
  Write-Host "*******************************************************************************" -ForegroundColor Red

  exit 1
}

catch
{
  Write-Host $_ -ForegroundColor Red
  if ($null -ne $_.Exception.InnerException)
  {
    Write-Host $_.Exception.InnerException.Message -ForegroundColor Red
    Write-Host $_.Exception.InnerException.ErrorCode -ForegroundColor Red
  }
  exit 1
}

finally
{
  # Try to log out
  try
  {
    Invoke-RestMethod -Uri "https://$($Hostname):$($Port)/identity-manager/api/v2/auth/token" -Method 'DELETE' -Headers $authHeader -WebSession $WebSession -TimeoutSec 5 -ErrorAction SilentlyContinue
  }
  catch {}
}
exit 0

