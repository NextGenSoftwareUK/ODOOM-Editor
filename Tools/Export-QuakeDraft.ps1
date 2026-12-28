param(
    [Parameter(Mandatory)][string]$Adventure,
    [Parameter(Mandatory)][ValidateSet('OQUAKE','OQUAKE2','OQUAKE3')][string]$Game,
    [Parameter(Mandatory)][string]$Source,
    [Parameter(Mandatory)][string]$DraftDirectory
)
$ErrorActionPreference = 'Stop'
$project = Join-Path $PSScriptRoot '../Source/OGEditorSDK'
dotnet build $project -clp:ErrorsOnly
if ($LASTEXITCODE) {throw 'SDK build failed'}
Add-Type -Path (Join-Path $project 'bin/Debug/netstandard2.0/OGEditorSDK.dll')
$inputMap = (Resolve-Path -LiteralPath $Source).Path
$level = [IO.Path]::GetFileNameWithoutExtension($inputMap)
$Game = $Game.ToUpperInvariant()
$stream = [IO.File]::OpenRead((Resolve-Path -LiteralPath $Adventure).Path)
try { $plan = [OGEditorSDK.OGAdventure]::Read($stream) } finally { $stream.Dispose() }
if (!($plan.Markers | Where-Object { $_.Game -ceq $Game -and $_.Level -ceq $level })) { throw "No placements for $Game $level" }
$links = $plan.ResolvePortals($Game,$level)
$folder = (New-Item -ItemType Directory -Path $DraftDirectory).FullName
$draft = Join-Path $folder ([IO.Path]::GetFileName($inputMap))
$plan.ApplyTo([OGEditorSDK.QuakeSourceHost]::new($Game,$level,$inputMap,$draft))
if ($links.Portals.Count) {
    $file = [IO.File]::Open([OGEditorSDK.OGMapSidecar]::GetSidecarPath($draft),[IO.FileMode]::CreateNew)
    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes([OGEditorSDK.OGMapSidecar]::Serialise($links))
        $file.Write($bytes,0,$bytes.Length)
    } finally { $file.Dispose() }
}
$points = @($plan.Markers | Where-Object { $_.Game -ceq $Game -and $_.Level -ceq $level -and $_.Kind -ceq 'Objective' })
if ($points.Count) {
    $local = [OGEditorSDK.OGAdventure]@{Version=1;Markers=$points}
    $file = [IO.File]::Open((Join-Path $folder "oasis_$level.objectives.json"),[IO.FileMode]::CreateNew)
    try { $local.Write($file) } finally { $file.Dispose() }
}
Write-Output $draft
