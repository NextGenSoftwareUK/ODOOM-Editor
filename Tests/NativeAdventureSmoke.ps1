$ErrorActionPreference = 'Stop'
$project = Join-Path $PSScriptRoot '../Source/OGEditorSDK'
dotnet build $project -clp:ErrorsOnly
if ($LASTEXITCODE) { throw 'Build failed' }
Add-Type -Path (Join-Path $project 'bin/Debug/netstandard2.0/OGEditorSDK.dll')
$root = [IO.Directory]::CreateDirectory((Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N')))).FullName
$src = Join-Path $root 'test.map'
$out = Join-Path $root 'draft.map'
try {
    $text = "{`n`"classname`" `"worldspawn`"`n// keep comments`n}`n"
    [IO.File]::WriteAllText($src,$text)
    $a = [OGEditorSDK.OGAdventure]::new()
    $a.Version = 1
    $a.Markers = foreach($kind in 'Arrival','Portal','Item','Objective') {
        [OGEditorSDK.OGPlacement]@{Id=[guid]::NewGuid();Kind=$kind;Game='OQUAKE';Level='e1m1';X=1.25;Y=-32;Z=64}
    }
    $a.Markers[0].Game = 'ODOOM'
    $a.Markers[0].Level = 'MAP02'
    $a.Markers[1].Destination = $a.Markers[0].Id
    $a.Markers[2].CatalogType = 2008
    $q = $a.Markers[3]
    $q.Game='ODOOM'; $q.Level='MAP02'; $q.Quest=[guid]::NewGuid(); $q.Objective=[guid]::NewGuid()
    $q.TriggerType='SectorTag'; $q.TriggerValue=5
    $ms = [IO.MemoryStream]::new()
    $a.Write($ms)
    $zero=[Text.Encoding]::UTF8.GetString($ms.ToArray()).Replace('"SectorTag"','"ScriptNumber"').Replace('"TriggerValue":5','"TriggerValue":0')
    $missing=$zero.Replace(',"TriggerValue":0','')
    if ($missing -eq $zero) {throw 'Missing field fixture not prepared'}
    $scriptPlan=[OGEditorSDK.OGAdventure]::Read([IO.MemoryStream]::new([Text.Encoding]::UTF8.GetBytes($zero)))
    if ($scriptPlan.Markers[3].TriggerValue -ne 0) {throw 'Lost explicit script zero'}
    try {
        [OGEditorSDK.OGAdventure]::Read([IO.MemoryStream]::new([Text.Encoding]::UTF8.GetBytes($missing)))
        throw 'Missing script number accepted'
    } catch [IO.InvalidDataException] {}
    $ms.Position=0
    $b = [OGEditorSDK.OGAdventure]::Read($ms)
    $duplicate=[OGEditorSDK.OGPlacement]@{Id=[guid]::NewGuid();Kind='Objective';Game='ODOOM';Level='MAP02';Quest=$q.Quest;Objective=$q.Objective;TriggerType='SectorTag';TriggerValue=6}
    $duplicatePlan=[OGEditorSDK.OGAdventure]@{Version=1;Markers=@($q,$duplicate)}
    try { $duplicatePlan.Write([IO.Stream]::Null); throw 'Ambiguous objective accepted' } catch [IO.InvalidDataException] {}
    $duplicate.Objective=[guid]::NewGuid()
    $duplicatePlan.Write([IO.Stream]::Null)
    $b.Markers[0].Z=128
    $p=$b.ResolvePortals('OQUAKE','e1m1').Portals[0]
    if ($p.DestinationZ -ne 128 -or $p.DestinationMap -ne 'MAP02' -or $b.Markers[3].Objective -ne $q.Objective) {throw 'Lost linkage'}
    $adapter=[OGEditorSDK.QuakeSourceHost]::new('OQUAKE','e1m1',$src,$out)
    $b.Markers[2].CatalogType=7026
    try { $b.ApplyTo($adapter); throw 'Unsupported ammo accepted' } catch [NotSupportedException] {}
    if (Test-Path $out) {throw 'Partial draft'}
    $q.Game='OQUAKE'; $q.Level='e1m1'
    try { $a.ApplyTo($adapter); throw 'Non-native sector accepted' } catch [NotSupportedException] {}
    $q.TriggerType='ThingTag'
    $a.ApplyTo($adapter)
    $draft=[IO.File]::ReadAllText($out)
    if (!$draft.StartsWith($text) -or !$draft.Contains('item_shells') -or !$draft.Contains('2008') -or !$draft.Contains('info_null') -or
        [IO.File]::ReadAllText($src) -cne $text) {throw 'Invalid source draft'}
    try { $a.ApplyTo($adapter); throw 'Overwrote existing file' } catch [IO.IOException] {}
    $b.Markers[0].Level='bad-level'
    try { $b.ResolvePortals('OQUAKE','e1m1'); throw 'Invalid level accepted' } catch [IO.InvalidDataException] {}
    $b.Markers[0].Level='MAP02'
    $b.Markers += [OGEditorSDK.OGPlacement]@{Id=[guid]::NewGuid();Kind='Portal';Game='OQUAKE';Level='e1m1';X=1;Y=-32;Z=512;Destination=$b.Markers[0].Id}
    try { $b.ResolvePortals('OQUAKE','e1m1'); throw 'Stacked portals accepted' } catch [IO.InvalidDataException] {}
    $a.Markers[1].Destination=[guid]::NewGuid()
    try { $a.ApplyTo($adapter); throw 'Dangling link accepted' } catch [IO.InvalidDataException] {}
    'PASS native draft, portal relocation, objective identity, unsupported item, overwrite and dangling link'
} finally {
    [IO.File]::Delete($src)
    [IO.File]::Delete($out)
    [IO.Directory]::Delete($root)
}
