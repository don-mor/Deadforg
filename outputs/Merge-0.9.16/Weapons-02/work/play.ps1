param([string]$Mode='rules',[string]$Tag='initial',[string]$Size='1600x900',[string]$Render='mobile',[int]$Limit=90,[int]$Frames=0,[switch]$Fixed,[switch]$Fast,[switch]$Strict)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$place=Join-Path $root 'Test'
$file=Join-Path $place 'Deadforge.exe'
if($Mode -notmatch '^[A-Za-z0-9_-]+$' -or $Tag -notmatch '^[A-Za-z0-9.,_+-]+$' -or $Size -notmatch '^\d+x\d+$'){throw 'invalid input'}
$log="qa-$Mode-$Tag.log"
$cfg=@('--log-file',$log,'--windowed','--resolution',$Size,'--disable-crash-handler','--audio-driver','Dummy','--max-fps','60')
if($Fast){$cfg[-1]='0';$cfg+='--disable-vsync'}
if($Render -eq 'headless'){$cfg+='--headless'}
else{
    $method=@{compat='gl_compatibility';full='forward_plus';mobile='mobile'}[$Render]
    if(!$method){throw 'renderer'}
    $cfg+=@('--rendering-method',$method,'--position','-8000,-3200')
}
if($Fixed){$cfg+=@('--fixed-fps','60')}
if($Frames -gt 0){$cfg+=@('--quit-after',"$Frames")}
if($Size -eq '5120x1440'){$cfg+='--borderless'}
if($Mode -ne 'boot'){$cfg+=@('--',$Mode,$Tag)}
$p=Start-Process -FilePath $file -ArgumentList $cfg -WorkingDirectory $place -WindowStyle Hidden -PassThru
if(!$p.WaitForExit($Limit*1000)){
    if(!$p.HasExited -and $p.Path -eq (Get-Item -LiteralPath $file).FullName){$p.Kill();$p.WaitForExit()}
    "Timed out $Mode, pid $($p.Id)"
}
$info=Get-Content -LiteralPath (Join-Path $place $log) -Encoding UTF8
$info | Select-Object -First 12
if($info.Count -gt 12){$info|Select-Object -Skip 12|Select-Object -Last 11}
$issues = @($info | Where-Object { $_ -match '^(ERROR:|SCRIPT ERROR:|SHADER ERROR:|USER ERROR:|FATAL:|ISSUE |FAIL )' })
if($Mode -like 'weap*' -and -not ($info -match "^VERDICT $Mode [1-9][0-9]* checks, 0 failures")) { $issues += "Missing successful verdict for $Mode" }
if($issues.Count){$issues|Select-Object -Unique -First 10}
"QA result $Mode/$Tag exit=$($p.ExitCode) issues=$($issues.Count)"
if($Strict -and ($p.ExitCode -ne 0 -or $issues.Count)){throw "Test $Mode failed $($p.ExitCode)"}
