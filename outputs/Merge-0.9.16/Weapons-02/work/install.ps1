# Install the verified, append-compatible pack. Never interrupt a running game.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$PythonExe)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$here = (Resolve-Path -LiteralPath (Split-Path -Parent $PSScriptRoot)).ProviderPath
$base = (Resolve-Path -LiteralPath (Join-Path $here '..\..\..')).ProviderPath
if ($here -ne (Join-Path $base 'outputs\Merge-0.9.16\Weapons-02')) {throw 'Expected existing game workspace'}
if ((Split-Path -Leaf $base) -ne 'Deadforge-0.9.7-windows-x86_64-release') { throw 'Unexpected installation root' }
function Assert-RealPath([string]$inside) {
    $abs = [IO.Path]::GetFullPath($inside)
    if (-not $abs.StartsWith(($base + '\'), [StringComparison]::OrdinalIgnoreCase)) {throw 'Outside installation'}
    $file = Get-Item -LiteralPath $abs -Force
    if ((Resolve-Path -LiteralPath $abs).ProviderPath -ne $abs) {throw 'Unexpected file'}
    for($p=$abs; $p.Length -ge $base.Length; $p=Split-Path -Parent $p){
        if(((Get-Item -LiteralPath $p -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0){throw "Link $p"}
    }
    return $file.FullName
}
function Confirm-Artifact([string]$file,[string]$expected) {
    [void](Assert-RealPath $file)
    if ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ne $expected){throw "Unexpected file content $file"}
}
$info=Get-Content -Raw -Encoding UTF8 -LiteralPath (Assert-RealPath (Join-Path $here 'checksums.json')) | ConvertFrom-Json
$old='4dabafc2b4f1b180d302c66895e8797017b269d8c2603a9189709e0b696253c0'
$new=(Get-Content -Encoding utf8 -Raw -LiteralPath (Assert-RealPath (Join-Path $here 'Test\Fixture\tested-sha256.txt'))).Trim()
if ($new -notmatch '^[a-f0-9]{64}$' -or $new -eq $old) {throw 'Expected playtested pack'}
if ($info.version -ne '0.9.16+mir.2' -or $info.contents.'Deadforge.pck' -ne $new) {throw 'Unexpected version'}
$target=Assert-RealPath (Join-Path $base 'Deadforge.pck')
$origin=Assert-RealPath (Join-Path $here 'Release\Deadforge.pck')
$previous=Assert-RealPath (Join-Path $here 'Backup\Deadforge.pck')
Confirm-Artifact $previous $old
Confirm-Artifact $origin $new
Confirm-Artifact (Join-Path $here $info.package) $info.zip
foreach($name in 'Deadforge.exe','contacts/contacts.dll','contacts/contacts.gdextension'){
    Confirm-Artifact (Join-Path $base $name) $info.contents.$name
}
if ((Get-FileHash -LiteralPath $target).Hash -eq $new) {Write-Output 'Already installed';return}
Confirm-Artifact $target $old
$tag=(Get-Content -Raw -LiteralPath (Assert-RealPath (Join-Path $here 'Test\Fixture\testname.txt'))).Trim()
if ($tag -notmatch '^[a-f0-9]{8}$') {throw 'Unexpected tag'}
foreach($operation in 'seed','read'){
    $demo=Assert-RealPath (Join-Path $here "Test\Fixture\qa-$operation-$tag.log")
    if (!(Select-String -Quiet -Pattern "FIXTURE $operation checks \d+ errors 0 success true" -LiteralPath $demo)) {throw 'Migration test missing'}
}
$demo=Assert-RealPath (Join-Path $here "Test\Fixture\qa-seed-$tag.log")
if (!(Select-String -Quiet -Pattern 'REOPEN earlier resources after replacement true' -LiteralPath $demo)) {throw 'Resource offset integration check'}
$running = @(Get-Process -Name 'Deadforge' -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq (Join-Path $base 'Deadforge.exe') })
$scratch=Assert-RealPath $PSScriptRoot
$stamp=[guid]::NewGuid().ToString('N')
$temp=Join-Path $scratch ($stamp+'.candidate.pck')
$rollback=Join-Path $scratch ($stamp+'.previous.pck')
if ((Test-Path -LiteralPath $temp) -or (Test-Path -LiteralPath $rollback)){throw 'Temp path occupied'}
[IO.File]::Copy($origin,$temp,$false)
Confirm-Artifact $temp $new
Confirm-Artifact $target $old
& $PythonExe (Join-Path $scratch 'snapshot.py') before
if ($LASTEXITCODE) {throw 'Backup / pack offset verification failed'}
Confirm-Artifact $target $old
[IO.File]::Replace($temp,$target,$rollback,$true)
Confirm-Artifact $target $new
Confirm-Artifact $rollback $old
Confirm-Artifact $previous $old
Remove-Item -LiteralPath $rollback
Write-Output "Installed $($info.version). Backup and live pack confirmed."
foreach($p in $running){
    if (!$p.HasExited) {Write-Output "Session $($p.Id) continues with the previous version."}
}
