'* ------------------------------------------------------------------------- */
'*                                                                           */
'*           Copyright (c) Robert Bosch GmbH PA-ATMO1/EES1 2013              */
'*                                                                           */
'* ------------------------------------------------------------------------- */
'*                                                                           */
'*    Filename      :   _readXmlEnvironment.Vbs                              */
'*    Project       :   OpCon plus standard script                           */
'*    Date          :   13.03.2014                                           */
'*    Version       :   V1.00                                                */
'*    Author        :   car2fe                                               */
'*                                                                           */
'* ------------------------------------------------------------------------- */
'*                                                                           */
'*    Short description                                                      */
'*    - reads XML variables into command/script environment                  */
'*                                                                           */
'* ------------------------------------------------------------------------- */
'*                                                                           */
'*    Moduleversions                                                         */
'*    - V1.00  13.03.2014 - car2fe                                           */
'*      initial version                                                      */
'*                                                                           */
'* ------------------------------------------------------------------------- */

'* ------------------------------------------------------------------------- */
'* Definitions                                                               */
'* ------------------------------------------------------------------------- */
Option Explicit    ' variables must be declared before use

'* ------------------------------------------------------------------------- */
'* Constants                                                                 */
'* ------------------------------------------------------------------------- */
Const OK              = 0  ' return value OK
Const ERR_ARGCOUNT    = 1  ' error argument count invalid  
Const ERR_XMLNOTEXIST = 2  ' error xml file does not exist
Const ERR_XMLINVALID  = 3  ' error xml file is invalid
Const ERR_NOXMLENTRY  = 4  ' error no xml entry found

'------------------------------------------------------------------------------
' Function      : main
'------------------------------------------------------------------------------
'
' Input         : command line arguments
'                 Args(0) - xml file to read
'                 Args(1) - optional additional prefix
'
' Output        : OK       - success
'                 ERR_xxx  - failure
'
'------------------------------------------------------------------------------
' Description   : main module (entry point)
'------------------------------------------------------------------------------

Private Args    ' arguments for script
Private Fso     ' file system object
Private XMLDoc  ' XMLDOM object
Private Nodes   ' list of XML nodes
Private Node    ' one XML node
Private Found   ' found items/nodes
Private Prefix  ' prefix for environment variables
Private OutputFile ' output file

' check command line argument count
Set Args = WScript.Arguments
If (Args.Count < 1) Then
  WScript.Quit(ERR_ARGCOUNT)
End If
If (Args.Count > 1) Then
  Prefix = Args(1)
Else
  Prefix = ""
End If

' check if file exists
Set Fso = CreateObject("Scripting.FileSystemObject")
If (Not Fso.FileExists(Args(0)) ) Then 
  WScript.Quit(ERR_XMLNOTEXIST)
End If

' get XMLDOM object
Set XMLDoc = CreateObject("Microsoft.XMLDOM")
XMLDoc.async = False

' load document
XMLDoc.load(Args(0)) 

' check if its valid
If (XMLDoc.parseError.errorCode <> 0) Then
  WScript.Quit(ERR_XMLINVALID)
End If

' get all elements with attribute "envVar" no matter where they are in hierarchy
Set Nodes=XMLDoc.selectNodes("//*[@envVar]")
Found = 0
For Each Node in Nodes
  Wscript.Echo Prefix & Replace(Node.getAttribute("envVar"), "%", "") & "=" & Node.Text
  Found = Found + 1
Next
 
If (Found > 0) Then 
  Wscript.Quit(OK)
Else
  Wscript.Quit(ERR_NOXMLENTRY)
End If
