rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *     Copyright (c) 2014-2024 Robert Bosch Manufacturing Solutions GmbH     */
rem *     All rights reserved.                                                  */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Filename      :   ErrorOutput.Bat                                      */
rem *    Project       :   OpCon plus standard script/batch                     */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Short description                                                      */
rem *    - outputs error strings and waits for user key                         */
rem *      parameters %1 - error string                                         */
rem *                 %2 - error number                                         */
rem *                 %3 - error source filename                                */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
rem *                                                                           */
rem *    Moduleversions                                                         */
rem *    - V1.10  17.12.2024 - car2fe                                           */
rem *      - Removed detection for stopping, did not work reliable              */
rem *      - If needed for automated deployment,                                */
rem *        define OCPENV_DEPLOY_NOSTOPONERROR before calling deploy batch     */
rem *    - V1.01  14.07.2017 - car2fe                                           */
rem *      corrected path for findstr                                           */
rem *    - V1.00  13.03.2014 - car2fe                                           */
rem *      initial version                                                      */
rem *                                                                           */
rem * ------------------------------------------------------------------------- */
setlocal
set ErrStr=%~1
rem set ErrStr=%ErrStr:~-65%
set SrcFile=%~nx3

echo.
echo.
echo *******************************************************************************
echo error source : %SrcFile%
echo error number : %2
echo error string : %ErrStr%
echo *******************************************************************************
echo.
echo.
if not defined OCPENV_DEPLOY_NOSTOPONERROR (
  pause
)
endlocal
