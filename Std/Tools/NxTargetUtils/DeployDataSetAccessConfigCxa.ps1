[cmdletbinding()]
Param(
  [Parameter(Mandatory = $True)]
  [string] $Hostname,

  [Parameter(Mandatory = $True)]
  [string] $Username,

  [Parameter(Mandatory = $True)]
  [string] $Passwrd,

  [Parameter(Mandatory = $True)]
  [int] $Port,

  [Parameter(Mandatory = $True)]
  [string] $LocalPath,
  
  # should be boolean, but as the docs confirm, it is impossible to pass a boolean parameter when calling powershell.exe from the command line
  [string] $DeleteConfig,

  # should be boolean, but as the docs confirm, it is impossible to pass a boolean parameter when calling powershell.exe from the command line
  [string] $DeployConfig,

  [int] $TimeoutSec = 10
)

try {
  $deployConfigBool = [Convert]::ToBoolean($DeployConfig)
}
catch {
  Write-Host "*******************************************************************************"  -ForegroundColor Red
  Write-Host "Could not convert parameter value ""$DeployConfig"" for $$DeployConfig to bool"   -ForegroundColor Red
  Write-Host "*******************************************************************************"  -ForegroundColor Red
  exit 1
}

try {
  $deleteConfigBool = [Convert]::ToBoolean($DeleteConfig)
}
catch {
  Write-Host "*******************************************************************************"  -ForegroundColor Red
  Write-Host "Could not convert parameter value ""$DeleteConfig"" for $$DeleteConfig to bool"   -ForegroundColor Red
  Write-Host "*******************************************************************************"  -ForegroundColor Red
  exit 1
}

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

# Resolve ..\ in the middle of the path
$LocalPath = [System.IO.Path]::GetFullPath($LocalPath).TrimEnd('\')

if (!(Test-Path -Path $LocalPath)) {
  Write-Host "Directory not found: $LocalPath" -ForegroundColor Yellow
  exit 1
}

$appFiles = Get-ChildItem -Path ($("$LocalPath")) -Filter "Config.xml" -Recurse
if ($appFiles.Count -eq 0) {
  Write-Host "No Config.xml files found in $LocalPath!" -ForegroundColor Yellow
  exit 1
}

# we need the username without hostname in it
$Username = $Username.Replace("$Hostname\", '')
# Force powershell/websocket to bypass proxy
$Proxy = New-object System.Net.WebProxy
$WebSession = new-object Microsoft.PowerShell.Commands.WebRequestSession
$WebSession.Proxy = $Proxy
# Create request body for bearer authentication
$bearerBody = New-Object "System.Collections.Generic.Dictionary[[String],[String]]"
$bearerBody.Add("name", $Username)
$bearerBody.Add("password", $Passwrd)

try {
  # Check if target system is reachable
  Write-Host 'Checking if target system is reachable...' -NoNewline 
  $ping = Test-Connection -ComputerName $Hostname -Count 1 -Quiet
  if ($false -eq $ping) {
    Write-Host ''
    Write-Host "*******************************************************************************" -ForegroundColor Red
    Write-Host "$Hostname not reachable - Please check IP address or hostname"                   -ForegroundColor Red
    Write-Host "*******************************************************************************" -ForegroundColor Red
    exit 1
  }
  Write-Host ' OK' -ForegroundColor Green

  # Create authorisation token
  Write-Host 'Create authorisation token...' -NoNewline 
  $uri = "https://$($Hostname):$($Port)/identity-manager/api/v2/auth/token"
  $method = 'POST'
  $respToken = Invoke-RestMethod -Uri $uri -Method $method -ContentType 'application/json' -Body $($bearerBody | ConvertTo-Json) -WebSession $WebSession -TimeoutSec $TimeoutSec -ErrorAction Stop
  $authHeader = New-Object "System.Collections.Generic.Dictionary[[String],[String]]"
  $authHeader.Add("Authorization", "$($respToken.token_type) $($respToken.access_token)")
  Write-Host ' OK' -ForegroundColor Green

  if ($deleteConfigBool) {
    # Create config
    Write-Host 'Delete configurations of DataSetAccess...' -NoNewline 
    $uri = "https://$($Hostname):$($Port)/nexeed/datasetaccess/api/v1/Configs"
    $method = 'DELETE'
    Invoke-RestMethod -Uri $uri -Method $method -Headers $authHeader -ContentType 'application/json' -WebSession $WebSession -TimeoutSec $TimeoutSec -ErrorAction Stop
    Write-Host ' OK' -ForegroundColor Green
  }
  if ($deployConfigBool) {
    foreach ($appFile in $appFiles) {

      $stationIdentifiers = Split-Path $appFile.FullName -Parent | Split-Path -Leaf

      # Read the content of the file
      $fileContent = Get-Content -Path $appFile.FullName -Raw
      # Convert the content to a byte array
      $byteArray = [System.Text.Encoding]::UTF8.GetBytes($fileContent)
      # Convert the byte array to a Base64 string
      $base64String = [Convert]::ToBase64String($byteArray)

      # Create config
      Write-Host 'Sending config to DataSetAccess...' -NoNewline 
      $uri = "https://$($Hostname):$($Port)/nexeed/datasetaccess/api/v1/Configs"
      $method = 'POST'
      Invoke-RestMethod -Uri $uri -Method $method -Headers $authHeader -ContentType 'application/json' -WebSession $WebSession -Body "{ ""stationIdentifier"": ""$($stationIdentifiers)"", ""fileData"": ""$($base64String)""}" -TimeoutSec $TimeoutSec -ErrorAction Stop
      Write-Host ' OK' -ForegroundColor Green
    }
  }
}
catch [System.Net.WebException] {
  Write-Host
  $message = $_.ErrorDetails.Message
  switch -Wildcard ($message) {
    '*Authentication failed*' {
      Write-Host "*******************************************************************************" -ForegroundColor Red
      Write-Host "Authentication on $Hostname failed - Please check username and/or password"      -ForegroundColor Red
      Write-Host "*******************************************************************************" -ForegroundColor Red
      exit 1
    }
    '*Conflict*' {
      $conflictResponse = $message | ConvertFrom-Json
      Write-Host "*******************************************************************************" -ForegroundColor Red
      Write-Host "Installation failed!"                                                            -ForegroundColor Red
      Write-Host $conflictResponse.dynamicDescription                                              -ForegroundColor Red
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
catch {
  Write-Host $_ -ForegroundColor Red
  if ($null -ne $_.Exception.InnerException) {
    Write-Host $_.Exception.InnerException.Message -ForegroundColor Red
    Write-Host $_.Exception.InnerException.ErrorCode -ForegroundColor Red
  }
  exit 1
}
finally {
  # Try to log out
  try {
    Invoke-RestMethod -Uri "https://$($Hostname):$($Port)/identity-manager/api/v2/auth/token" -Method 'DELETE' -Headers $authHeader -WebSession $WebSession -TimeoutSec 5 -ErrorAction SilentlyContinue
  }
  catch {}
}
