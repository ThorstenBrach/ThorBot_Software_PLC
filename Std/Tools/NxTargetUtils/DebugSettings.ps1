$prj      = 'D:\PlusDev\Projects\DeployPowershell\Deploy Powershell V5.11'
$hostname = '10.61.89.194'

$prjCfg.ProjectPath               = "$prj\CanRaw"
$prjCfg.ProjectTargetPath         = "$prj\CanRaw\Targets"
$prjCfg.StdPath                   = "$prj\Std"
$prjCfg.StdUtilsPath              = "$prj\Std\Tools\NxTargetUtils"
$prjCfg.RatClientScript           = "$prj\Std\Tools\NxTargetUtils\Nexeed.RAT\Bosch.Nexeed.Automation.RAT.Client.ps1"

$prjCfg.Host.Hostname             = $hostname
$prjCfg.Host.Username             = "$hostname\NexeedAdmin"
$prjCfg.Host.Password             = 'NexeeddAdminn'
$prjCfg.Host.Filename             = "$prj\CanRaw\Targets\_IPC_temp.nxhc"

$prjCfg.Deploy.CertAppName        = 'ControlPlusStudio(RAT)'
$prjCfg.Deploy.HmiVersion         = 'V5_11'
$prjCfg.Deploy.IsPlc              = $true
$prjCfg.Deploy.PlcType            = 'BTC'
$prjCfg.Deploy.ServiceTimeout     = 120
$prjCfg.Deploy.StopProcessTimeout = 60
$prjCfg.Deploy.Filename           = "$prj\CanRaw\Targets\_IPC_temp.nxdc"

$prjCfg.Target.AdminAccount        = "NexeedAdmin"
$prjCfg.Target.UserAccount         = "NexeedUser"
$prjCfg.Target.BootLabel           = "OPCONBOOT"
$prjCfg.Target.DataLabel           = "OPCONDATA"
$prjCfg.Target.ServiceLabel        = "OpConPE"
$prjCfg.Target.AppPath             = "C:\OpconApp"
$prjCfg.Target.DataPath            = "D:\OpconData"
$prjCfg.Target.SysPath             = "C:\windows\Opcon"
$prjCfg.Target.CertPath            = "C:\NexeedLocal"
$prjCfg.Target.LicPath             = "C:\NexeedLocal"
$prjCfg.Target.Mode                = "PLC"
$prjCfg.Target.ControlType         = "VPB40.4"
$prjCfg.Target.ControlSubType      = "i7-6820EQ"
$prjCfg.Target.ControlDescription  = "Intel(R) Core(TM) i7-6820EQ CPU @ 2.80GHz"
$prjCfg.Target.ControlManufacturer = "Bosch Rexroth AG"
$prjCfg.Target.ControlOs           = "W10LTSC2019"
$prjCfg.Target.ControlOsBits       = "64"
$prjCfg.Target.SysRegEntry         = "HKLM\SOFTWARE\Robert Bosch GmbH\OpconPlus"
