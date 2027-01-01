param([int]$TimeoutSeconds=85,[string]$Size='1280x720',[ValidateSet("weapons")][string]$Scenario="weapons")
$ErrorActionPreference='Stop'
$place=Join-Path (Split-Path -Parent $PSScriptRoot) 'Test'
$file=Join-Path $place 'Deadforge.exe'
$socket=[System.Net.Sockets.UdpClient]::new([System.Net.IPEndPoint]::new([System.Net.IPAddress]::Loopback,0))
try{$portNumber=$socket.Client.LocalEndPoint.Port}finally{$socket.Dispose()}
$active=@()
$readyFile=Join-Path $place "cityhost-ready-$portNumber.txt"
try{
    $until=[DateTime]::UtcNow.AddSeconds($TimeoutSeconds)
    foreach($side in 'cityhost','cityguest'){
        $log='qa-'+$side+'-'+$Scenario+'.log'
        $parameters=@('--log-file',$log,'--windowed','--resolution',$Size,'--disable-crash-handler',
            '--audio-driver','Dummy','--max-fps','60','--rendering-method','forward_plus',
            '--position','-7000,-2000','--',$side,$Scenario,[string]$portNumber)
        $proc=Start-Process -FilePath $file -WorkingDirectory $place -WindowStyle Hidden -ArgumentList $parameters -PassThru
        $logfile=Join-Path $place $log
        $active+=@([PSCustomObject]@{Role=$side;Process=$proc;Log=$logfile})
        if($side -eq 'cityhost'){
            do{
                if($proc.HasExited -or ([DateTime]::UtcNow -gt $until)){throw 'Loopback host initialization failed'}
                Start-Sleep -Milliseconds 200
            }until((Test-Path -LiteralPath $readyFile) -and ((Get-Content -LiteralPath $readyFile -Raw) -eq [string]$proc.Id))
        }
    }
    $success=$true
    $proofs=@()
    foreach($slot in $active){
        $wait=[Math]::Max(1,[int](($until-[DateTime]::UtcNow).TotalMilliseconds))
        if(-not $slot.Process.WaitForExit($wait)){throw "Timeout waiting for $($slot.Role)"}
        $lines=Get-Content -LiteralPath $slot.Log -Encoding utf8 -Raw
        $lines
        $proofs+=@([regex]::Matches($lines,'(?im)^PROOF \w+ (3 [0-9a-f]{64} 030100 [0-9a-f]{64})\r?$')|ForEach-Object {$_.Groups[1].Value})
        $success=$success -and ($slot.Process.ExitCode -eq 0) -and ($lines -match 'COOP RESULT 0') -and ($lines -notmatch '(?im)^(?:SCRIPT ERROR|SHADER ERROR|ERROR):')
    }
    if($Scenario -eq 'return' -and ($proofs.Count -ne 4 -or @($proofs | Select-Object -Unique).Count -ne 1)){throw "Mismatched ground"}
    if(-not $success){throw 'Cooperative play failed in the isolated profile'}
    "Verified $Scenario"
}finally{
    foreach($slot in $active){
        if(-not $slot.Process.HasExited -and $slot.Process.Path -eq (Get-Item -LiteralPath $file).FullName){$slot.Process.Kill(); $slot.Process.WaitForExit()}
        $slot.Process.Dispose()
    }
    if((Test-Path -LiteralPath $readyFile) -and ((Split-Path -Parent (Resolve-Path -LiteralPath $readyFile).ProviderPath) -eq (Resolve-Path -LiteralPath $place).ProviderPath)){Remove-Item -LiteralPath $readyFile}
}
