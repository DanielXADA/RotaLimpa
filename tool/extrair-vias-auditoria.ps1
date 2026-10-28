param([string]$SourceDirectory = 'D:\Desenvolvimento\backups\auditoria-percurso-2026-10-04')
$ErrorActionPreference='Stop'
$rootTask=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$refTask=Get-Content (Join-Path $rootTask 'docs/rotas/belem-pedreira-marco-canudos.geojson') -Raw | ConvertFrom-Json
$routeTask=Get-Content (Join-Path $rootTask 'docs/rotas/canudos-saobras-osrm-2026-10-04.json') -Raw | ConvertFrom-Json
$namesTask=@($refTask.features.properties.rua)+@($routeTask.routes[0].legs[0].steps.name)
$proposalFileTask=Join-Path $rootTask 'docs/rotas/saobras-osrm-revisao-2026-10-04.json'
if(Test-Path -LiteralPath $proposalFileTask) {
 $proposalTask=Get-Content -LiteralPath $proposalFileTask -Raw | ConvertFrom-Json
 foreach($legTask in $proposalTask.routes[0].legs) {$namesTask+=@($legTask.steps.name)}
}
$nodesTask=@{}; $waysTask=@{}; $allWaysTask=@{}; $relationsTask=@{}
for($iTask=0;$iTask -lt 3;$iTask++) {
 [xml]$mapTask=Get-Content (Join-Path $SourceDirectory "belem-auditoria-faixa$iTask-2026-10-04.osm") -Raw
 foreach($nTask in $mapTask.osm.node) { $nodesTask[[string]$nTask.id]=@([double]::Parse($nTask.lon,[cultureinfo]::InvariantCulture),[double]::Parse($nTask.lat,[cultureinfo]::InvariantCulture)) }
 foreach($wTask in $mapTask.osm.way) {
  $tagsTask=@{}; foreach($tTask in $wTask.tag) {$tagsTask[[string]$tTask.k]=[string]$tTask.v}
  if($tagsTask.highway) { $allWaysTask[[string]$wTask.id]=@{id=[string]$wTask.id;nodes=@($wTask.nd | ForEach-Object {[string]$_.ref});tags=$tagsTask} }
 }
 foreach($rTask in $mapTask.osm.relation) {
  $tagsTask=@{}; foreach($tTask in $rTask.tag) {$tagsTask[[string]$tTask.k]=[string]$tTask.v}
  if($tagsTask.type -eq 'restriction') {$relationsTask[[string]$rTask.id]=@{id=[string]$rTask.id;tags=$tagsTask;members=@($rTask.member | ForEach-Object {@{type=[string]$_.type;ref=[string]$_.ref;role=[string]$_.role}})}}
 }
}
foreach($wTask in $allWaysTask.Values) {
 $nearTask=$false
 foreach($idTask in $wTask.nodes) {
  $coordTask=$nodesTask[$idTask]
  if($coordTask -and $coordTask[0] -ge -48.472 -and $coordTask[0] -le -48.464 -and $coordTask[1] -ge -1.458 -and $coordTask[1] -le -1.445) {$nearTask=$true;break}
 }
 if(($namesTask -contains $wTask.tags.name) -or $nearTask) {$waysTask[$wTask.id]=$wTask}
}
$relatedTask=@($relationsTask.Values | Where-Object {$foundTask=$false;foreach($mTask in $_.members) {if($mTask.type -eq 'way' -and $waysTask.ContainsKey($mTask.ref)) {$foundTask=$true}};$foundTask})
foreach($rTask in $relatedTask) {foreach($mTask in $rTask.members) {if($mTask.type -eq 'way' -and $allWaysTask.ContainsKey($mTask.ref)) {$waysTask[$mTask.ref]=$allWaysTask[$mTask.ref]}}}
$selectedNodesTask=@{};foreach($wTask in $waysTask.Values) {foreach($idTask in $wTask.nodes) {if($nodesTask.ContainsKey($idTask)) {$selectedNodesTask[$idTask]=$nodesTask[$idTask]}}}
$selectedRelationsTask=@($relationsTask.Values | Where-Object {$foundTask=$false;foreach($mTask in $_.members) {if($mTask.type -eq 'way' -and $waysTask.ContainsKey($mTask.ref)) {$foundTask=$true}};$foundTask})
$dataTask=@{consultadoEm=[DateTimeOffset]::Now.ToString('o');fonte='https://api.openstreetmap.org/api/0.6/map';nodes=$selectedNodesTask;ways=@($waysTask.Values);restrictions=$selectedRelationsTask}
[IO.File]::WriteAllText((Join-Path $rootTask 'docs/rotas/belem-vias-auditoria-2026-10-04.json'),($dataTask | ConvertTo-Json -Depth 12))
Write-Output "Vias selecionadas: $($waysTask.Count); nós: $($selectedNodesTask.Count); relações: $($selectedRelationsTask.Count)"



