# ------------------------------------------------------------------------- #
#                                                                           #
#    Copyright (c) Robert Bosch Manufacturing Solutions GmbH                #
#    All rights reserved.                                                   #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Filename      :   DeploySnap.ps1                           #
#    Project       :   Nexeed Automation Control plus                       #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Short description                                                      #
#    - Installs all app/snap files from a given directory to a ctrlX target #
#                                                                           #
# ------------------------------------------------------------------------- #
#                                                                           #
#    Moduleversions                                                         #
#    - V1.00  2024-11-11                                                    #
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
  [string] $AppDir,

  [Parameter(Mandatory=$True)]
  [string] $Port,

  [int] $TimeoutSec = 10,

  # should be boolean, but as the docs confirm, it is impossible to pass a boolean parameter when calling powershell.exe from the command line
  [string] $AllowUnknownApps = 'True'
)

try
{
  $allowUnknowsAppsBool = [Convert]::ToBoolean($AllowUnknownApps)
}
catch
{
  Write-Host "*******************************************************************************"         -ForegroundColor Red
  Write-Host "Could not convert parameter value ""$AllowUnknownApps"" for $$AllowUnknownApps to bool"  -ForegroundColor Red
  Write-Host "*******************************************************************************"         -ForegroundColor Red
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

if (!(Test-Path -Path $AppDir))
{
  Write-Host "Directory not found: $AppDir" -ForegroundColor Yellow
  exit 1
}

$appFiles = Get-ChildItem -Path ($("$AppDir\*.app"), $("$AppDir\*.snap"))
if ($appFiles.Count -eq 0)
{
  Write-Host "No *.app/*.snapp files found in $AppDir!" -ForegroundColor Yellow
  exit 1
}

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
try
{
  # Check if target system is reachable
  Write-Host 'Checking if target system is reachable...' -NoNewline 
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
  Write-Host 'Create authorisation token...' -NoNewline 
  $uri = "https://$($Hostname):$($Port)/identity-manager/api/v2/auth/token"
  $method = 'POST'
  $respToken = Invoke-RestMethod -Uri $uri -Method $method -ContentType 'application/json' -Body $($bearerBody | ConvertTo-Json) -WebSession $WebSession -TimeoutSec $TimeoutSec -ErrorAction Stop
  $authHeader = New-Object "System.Collections.Generic.Dictionary[[String],[String]]"
  $authHeader.Add("Authorization", "$($respToken.token_type) $($respToken.access_token)")
  Write-Host ' OK' -ForegroundColor Green
  # Read type plate
  Write-Host 'Reading type plate...' -NoNewline 
  $uri = "https://$($Hostname):$($Port)/system/api/v1/typeplate"
  $method = 'GET'
  $respTypePlate = Invoke-RestMethod -Uri $uri -Method $method -WebSession $WebSession -TimeoutSec $TimeoutSec -ErrorAction Stop
  Write-Host ' OK' -ForegroundColor Green
  Write-Host "Connected with $($respTypePlate.typeCode) serialNo $($respTypePlate.serialNumber)"
  if ($allowUnknowsAppsBool)
  {
    # Allow Unknown apps
    Write-Host 'Updating package-manager settings...' -NoNewline
    $uri = "https://$($Hostname):$($Port)/package-manager/api/v1/settings"
    $method = 'PUT'
    $discard = Invoke-RestMethod -Uri $uri -Method $method -Headers $authHeader -ContentType 'application/json' -Body "{ ""allowUnknownApps"": true}" -WebSession $WebSession -TimeoutSec $TimeoutSec -ErrorAction Stop
    Write-Host ' OK' -ForegroundColor Green
  }
  foreach ($appFile in $appFiles)
  {
    # Install app
    $appPath = $AppFile.FullName
    Write-Host "Installing $appPath..." -NoNewline
    $uri = "https://$($Hostname):$($Port)/package-manager/api/v1/packages"
    $method = 'POST'
    $fileBytes = [System.IO.File]::ReadAllBytes($appPath);
    $fileAsString = [System.Text.Encoding]::GetEncoding('ISO-8859-1').GetString($fileBytes);
    $boundary = [System.Guid]::NewGuid().ToString(); 
    $LF = "`r`n";
    $bodyLines = (
      "--$boundary",
      "Content-Disposition: form-data; name=`"file`"; filename=`"$(Split-Path -leaf $appPath)`"",
      "Content-Type: application/octet-stream",
      '',
      $fileAsString,
      "--$boundary",
      "Content-Disposition: form-data; name=`"update`"",
      '',
      "true",
      "--$boundary--" 
    ) -join $LF
    $respInstall = Invoke-WebRequest -Uri $uri -Method $method -Headers $authHeader -ContentType "multipart/form-data; boundary=$boundary" -Body $bodyLines -WebSession $WebSession -TimeoutSec $TimeoutSec -ErrorAction Stop
    if ($respInstall.StatusCode -eq [System.Net.HttpStatusCode]::Accepted)
    {
      Write-Host " Request accepted" -ForegroundColor Green
      $location = $respInstall.Headers.Location;
      $uri = "https://$($Hostname):$($Port)/package-manager/api/v1$location"
      $method = 'GET'
      do
      {
        $respProgress = Invoke-RestMethod -Uri $uri -Method $method -Headers $authHeader -WebSession $WebSession -TimeoutSec $TimeoutSec -ErrorAction Stop
        if ($respProgress.state -eq "Done")
        {
          Write-Host
          Write-Host "Installation successful"  -Fore Green
          break
        }
        elseif ($respProgress.state -eq "Failed")
        {
          Write-Host
          Write-Host "*******************************************************************************" -ForegroundColor Red
          Write-Host "Installation failed!"                                                            -ForegroundColor Red
          Write-Host "*******************************************************************************" -ForegroundColor Red
          exit 1
        }
        Start-Sleep -Seconds 1
        Write-Host '.' -NoNewline
      }
      While ($true)
    }
    else
    {
      Write-Host " Failed" -ForegroundColor Red
      # probably never happens as all 4xx and 5xx responses are generating an exception
      exit 1
    }
  }
}
catch [System.Net.WebException]
{
  Write-Host
  $message = $_.ErrorDetails.Message
  switch -Wildcard ($message)
  {
    '*Authentication failed*'
    {
      Write-Host "*******************************************************************************" -ForegroundColor Red
      Write-Host "Authentication on $Hostname failed - Please check username and/or password"      -ForegroundColor Red
      Write-Host "*******************************************************************************" -ForegroundColor Red
      exit 1
    }
    '*Conflict*'
    {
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

