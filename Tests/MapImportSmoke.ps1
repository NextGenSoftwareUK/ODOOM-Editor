# Run in a fresh PowerShell 7 process from the repository.
$ErrorActionPreference = 'Stop'
$project = Join-Path $PSScriptRoot '../Source/OGEditorSDK'
dotnet build $project -v:q
if ($LASTEXITCODE) { throw 'SDK build failed' }
Add-Type -Path (Join-Path $project 'bin/Debug/netstandard2.0/OGEditorSDK.dll')
$root = [IO.Directory]::CreateDirectory((Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N')))).FullName
$source = Join-Path $root 'room.map'
$output = Join-Path $root 'room.wad'
try {
    # Original test slab. This exercises the shared text syntax, not every game dialect.
    @'
{
"classname" "worldspawn"
{
( 0 0 0 ) ( 0 128 0 ) ( 128 128 0 ) STONE 0 0 0 1 1
( 0 0 16 ) ( 128 128 16 ) ( 0 128 16 ) STONE 0 0 0 1 1
( 0 0 0 ) ( 128 0 0 ) ( 128 0 16 ) STONE 0 0 0 1 1
( 128 128 0 ) ( 0 128 0 ) ( 0 128 16 ) STONE 0 0 0 1 1
( 0 128 0 ) ( 0 0 0 ) ( 0 0 16 ) STONE 0 0 0 1 1
( 128 0 0 ) ( 128 128 0 ) ( 128 128 16 ) STONE 0 0 0 1 1
}
}
{
"classname" "info_player_start"
"origin" "64 32 48"
}
'@ | Set-Content -LiteralPath $source -Encoding ascii
    $converter = [OGEditorSDK.MapFormat.OGMapConverter]::new()
    $reader = [OGEditorSDK.MapFormat.Adapters.DoomAdapter]::new()
    foreach ($format in 'quake','quake2','quake3') {
        $result = $converter.Convert($source,$format,$output,'doom')
        if (!$result.Success) { throw "$format conversion failed" }
        $map = $reader.Read($output)
        if ($map.MapName -ne 'MAP01' -or $map.WorldGeometry.Count -ne 1 -or
            $map.WorldGeometry[0].Linedefs.Count -ne 4 -or $map.PointEntities.Count -ne 1 -or
            $map.PointEntities[0].Classname -ne 'doom_thing_0001' -or
            $map.PointEntities[0].Origin.X -ne 64 -or $map.PointEntities[0].Origin.Y -ne 32) {
            throw "$format lost the sector or player start"
        }
        Write-Output "$format passed"
    }
    $textWriter = [OGEditorSDK.MapFormat.Adapters.UDMFAdapter]::new()
    $textWriter.Write($map, $source)
    $result = $converter.Convert($source, 'udmf', $output, 'doom')
    if (!$result.Success) { throw 'UDMF conversion failed' }
    $map = $reader.Read($output)
    if ($map.WorldGeometry.Count -ne 1 -or $map.WorldGeometry[0].Linedefs.Count -ne 4 -or
        $map.PointEntities.Count -ne 1 -or $map.PointEntities[0].Classname -ne 'doom_thing_0001') {
        throw 'UDMF lost the sector or player start'
    }
    Write-Output 'UDMF passed'
} finally {
    [IO.File]::Delete($source)
    [IO.File]::Delete($output)
    [IO.Directory]::Delete($root)
}
