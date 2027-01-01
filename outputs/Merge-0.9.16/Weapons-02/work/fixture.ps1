param([Parameter(Mandatory)][string]$PythonExe)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath (Split-Path -Parent $PSScriptRoot)).ProviderPath
if ($root -ne (Join-Path $PWD.Path 'outputs\Merge-0.9.16\Weapons-02')){throw 'Wrong development root'}
& $PythonExe "$PSScriptRoot\fixture.py"
if ($LASTEXITCODE) {throw 'fixture build'}
$dir=(Resolve-Path -LiteralPath (Join-Path $root 'Test\Fixture')).ProviderPath
if ($dir -ne "$root\Test\Fixture") {throw 'Fixture directory'}
$tag=(Get-Content -Raw -LiteralPath "$dir\testname.txt").Trim()
if ($tag -notmatch '^[a-f0-9]{8}$') {throw 'Unexpected tag'}
$exe=Join-Path $dir 'Deadforge.exe'
$marker="$dir\switch-$tag"
$cfg=@('--headless','--disable-crash-handler','--audio-driver','Dummy','--max-fps','35','--quit-after','1300')
foreach ($op in @('seed','read')){
    $log="qa-$op-$tag.log"
    $p=Start-Process -FilePath $exe -WorkingDirectory $dir -WindowStyle Hidden -PassThru -ArgumentList ($cfg+@('--log-file',$log,'--',$op,$tag))
    if ($op -eq 'seed'){
        $until=[DateTime]::UtcNow.AddSeconds(14)
        do {
            if ($p.HasExited -or [DateTime]::UtcNow -gt $until) {break}
            if((Test-Path -LiteralPath "$dir\$log") -and (Select-String -Quiet -Pattern '^(?:SCRIPT ERROR:|FAIL |ERROR:)' -LiteralPath "$dir\$log")){
                if(!$p.HasExited -and $p.Path -eq $exe){$p.Kill();$p.WaitForExit()}
                break
            }
            Start-Sleep -Milliseconds 150
        }until((Test-Path -LiteralPath "$marker.ready") -and (Get-Content -Raw -LiteralPath "$marker.ready") -eq [string]$p.Id)
        if((Test-Path -LiteralPath "$marker.ready") -and !$p.HasExited){
            foreach ($path in @("$root\Test",$dir,"$dir\Deadforge.pck","$dir\next.pck")){
                if((Resolve-Path -LiteralPath $path).ProviderPath -ne $path -or ((Get-Item -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint)) {throw 'Unexpected fixture path'}
            }
            $older="$dir\previous-$tag.pck"
            [IO.File]::Replace("$dir\next.pck","$dir\Deadforge.pck",$older,$true)
            [IO.File]::WriteAllText("$marker.go","1")
        }
    }
    if (!$p.WaitForExit(42000)){throw 'Demo timeout'}
    $text=Get-Content -Encoding utf8 -Raw -LiteralPath "$dir\$log"
    $text
    if($p.ExitCode -ne 0 -or $text -notmatch "FIXTURE $op checks \d+ errors 0 success true" -or $text -match '(?im)^(?:ERROR:|FAIL |SCRIPT ERROR:)'){throw "Check $op"}
}
