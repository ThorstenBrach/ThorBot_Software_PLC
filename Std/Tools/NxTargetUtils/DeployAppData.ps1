[cmdletbinding()]
Param(
  [Parameter(Mandatory=$True)]
  [string] $Hostname,

  [Parameter(Mandatory=$True)]
  [string] $Username,

  [Parameter(Mandatory=$True)]
  [string] $Passwrd,

  [Parameter(Mandatory=$True)]
  [int] $Port,

  [Parameter(Mandatory=$True)]
  [string] $LocalPath,

  [Parameter(Mandatory=$True)]
  [string] $RemotePath,

  # should be boolean, but as the docs confirm, it is impossible to pass a boolean parameter when calling powershell.exe from the command line
  [string] $RemoveSubDirs = $False,

  # should also be boolean
  [string] $RemoveFiles = $False
)

try
{
  $removeSubDirsBool = [Convert]::ToBoolean($RemoveSubDirs)
}
catch
{
  Write-Host "*******************************************************************************"  -ForegroundColor Red
  Write-Host "Could not convert parameter value ""$RemoveSubDirs"" for $$RemoveSubDirs to bool" -ForegroundColor Red
  Write-Host "*******************************************************************************"  -ForegroundColor Red
  exit 1
}

try
{
  $removeFilesBool = [Convert]::ToBoolean($RemoveFiles)
}
catch
{
  Write-Host "*******************************************************************************"  -ForegroundColor Red
  Write-Host "Could not convert parameter value ""$RemoveFiles"" for $$RemoveFiles to bool"     -ForegroundColor Red
  Write-Host "*******************************************************************************"  -ForegroundColor Red
  exit 1
}

Add-Type -AssemblyName 'System.Net.Http'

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

# Define custom WebRequest function to allow WebDav-Methods PROPFIND and MKCOL
# With PowerShell 6 use "Invoke-RestMethod -CustomMethod" instead
function Invoke-CustomRequest($method, $url)
{
  $handler = New-Object -TypeName System.Net.Http.HttpClientHandler;
  $handler.Proxy = $proxy
  $httpClient = New-Object -TypeName System.Net.Http.HttpClient $handler;
  $httpClient.DefaultRequestHeaders.Authorization = $authH.Authorization
  $methodObject = New-Object -TypeName System.Net.Http.HttpMethod $method
  $request = New-Object -TypeName System.Net.Http.HttpRequestMessage $methodObject, $url
  $request.Headers.Add('Depth', '1')
  $result = $httpClient.SendAsync($request).GetAwaiter().GetResult()
  if ($result.IsSuccessStatusCode)
  {
    return $result.Content.ReadAsStringAsync().Result
  }
  switch ($result.StatusCode)
  {
    "Forbidden"
    {
      Write-Host "*******************************************************************************" -ForegroundColor Red
      Write-Host "Access forbidden - Please check username and/or password"                        -ForegroundColor Red
      Write-Host "*******************************************************************************" -ForegroundColor Red
      exit 1
    }
  }
}

# we need the username without hostname in it
$Username = $Username.Replace("$Hostname\", '')
# Force powershell/websocket to bypass proxy
$proxy = New-object System.Net.WebProxy
$webSession = new-object Microsoft.PowerShell.Commands.WebRequestSession
$webSession.Proxy = $Proxy
# Define custom auth header
$authH = @{Authorization='Basic {0}' -f [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes(("${Username}:${Passwrd}")))};
# Resolve ..\ in the middle of the path
$LocalPath = [System.IO.Path]::GetFullPath($LocalPath).TrimEnd('\')

if (Test-Path -Path "$LocalPath")
{
  if (Test-Path -Path "$LocalPath" -PathType leaf)
  {
    $remoteDir = $RemotePath.Substring(0, $RemotePath.LastIndexOf('/') + 1)
    $sourceIsFile = $true
  }
  else
  {
    $remoteDir = $RemotePath
    $sourceIsFile = $false
  }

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

  try
  {
    $result = Invoke-CustomRequest -Method "PROPFIND" -Url "https://${Hostname}:${Port}${remoteDir}"
  }
  catch
  {
    if ($_.Exception.InnerException.InnerException -is [System.Net.WebException])
    {
      Write-Host "*******************************************************************************" -ForegroundColor Red
      Write-Host "$($_.Exception.InnerException.InnerException.Message)"                           -ForegroundColor Red
      if ($_.Exception.InnerException.InnerException.Status -eq "ConnectFailure")
      {
        Write-Host "Please check port"                                                             -ForegroundColor Red
      }
      Write-Host "*******************************************************************************" -ForegroundColor Red
    }
    exit 1
  }
  if ([string]::IsNullOrEmpty($result))
  {
    Invoke-CustomRequest -Method "MKCOL" -Url "https://${Hostname}:${Port}${remoteDir}"
  }
  else
  {
    if ($removeSubDirsBool -or $removeFilesBool)
    {
      $paths = $result | Select-Xml -XPath "//*[local-name()='href']" | ForEach-Object { $_.Node.'#text' }
      foreach ($path in $paths)
      {
        if ($path -eq $remoteDir)
        {
          continue
        }
        $isDir = $path.EndsWith('/')
        if (($isDir -and $removeSubDirsBool) -or (!$isDir -and $removeFilesBool))
        {
          Write-Host "Deleting ""$path"""
          $discard = Invoke-CustomRequest -Method "DELETE" -Url "https://${Hostname}:${Port}${path}"
        }
      }
    }
  }
  
  if ($sourceIsFile)
  {
    $discard = Invoke-WebRequest -Method "PUT" -Headers $authH -Infile "${LocalPath}" -Uri "https://${Hostname}:${Port}${RemotePath}" -WebSession $webSession
  }
  else
  {
    foreach ($subDir in Get-ChildItem -Path "$LocalPath" -Directory -Recurse)
    {
      $relPath = $subDir.FullName.Substring($LocalPath.Length + 1).Replace('\', '/')
      Write-Host "Creating directory ""${remoteDir}${relPath}"""
      $discard = Invoke-CustomRequest -Method "MKCOL" -Url "https://${Hostname}:${Port}${remoteDir}${relPath}"
    }
    foreach ($file in Get-ChildItem -Path "$LocalPath" -File -Recurse)
    {
      Write-Host "Copying ""$($file.FullName)"""
      $relPath = $file.FullName.Substring($LocalPath.Length + 1).Replace('\', '/')
      $discard = Invoke-WebRequest -Method "PUT" -Headers $authH -InFile "$($file.FullName)" -Uri "https://${Hostname}:${Port}${remoteDir}${relPath}" -WebSession $webSession
    }
  }
}
else
{
  Write-Host "*******************************************************************************" -ForegroundColor Red
  Write-Host "Local path $LocalPath not found"                                                 -ForegroundColor Red
  Write-Host "*******************************************************************************" -ForegroundColor Red
  exit 1
}
