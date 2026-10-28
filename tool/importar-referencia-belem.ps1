param([Parameter(Mandatory=$true)][string]$SourceDirectory)
$ErrorActionPreference='Stop'
$nodesTask=@{}; $waysTask=@{}
foreach($filenameTask in @('north.osm','south.osm')){
 [xml]$mapTask=Get-Content -Raw -LiteralPath (Join-Path $SourceDirectory $filenameTask)
 foreach($nodeTask in $mapTask.osm.node){$nodesTask[$nodeTask.id]=@([double]$nodeTask.lat,[double]$nodeTask.lon)}
 foreach($wayTask in $mapTask.osm.way){$waysTask[$wayTask.id]=$wayTask}
}
$legsTask=@(
 @('Travessa Vileta','492644100','2434357591'),
 @('Avenida João Paulo II','2434357591','370205941'),
 @('Avenida Ceará','370205941','2173956135'),
 @('Travessa Guerra Passos','2173956135','491630274'),
 @('Avenida Cipriano Santos','491630274','370760234'),
 @('Travessa Francisco Monteiro','370760234','370760134'),
 @('Rua Doutor Silva Rosado','370760134','491631795'),
 @('Travessa Segunda de Queluz','491631795','370760237'))
$featuresTask=@(); $totalTask=0
foreach($legTask in $legsTask){
 $graphTask=@{}
 foreach($wayTask in $waysTask.Values){
  $tagsTask=@{};foreach($tagTask in $wayTask.tag){$tagsTask[$tagTask.k]=$tagTask.v}
  if($tagsTask.name -ne $legTask[0] -or !$tagsTask.highway){continue}
  $idsTask=@($wayTask.nd.ref)
  for($iTask=0;$iTask -lt $idsTask.Count-1;$iTask++){
   $aTask=$idsTask[$iTask];$bTask=$idsTask[$iTask+1]
   if(!$graphTask.ContainsKey($aTask)){$graphTask[$aTask]=@()}
   if(!$graphTask.ContainsKey($bTask)){$graphTask[$bTask]=@()}
   if($tagsTask.oneway -ne '-1'){$graphTask[$aTask]+=$bTask}
   if($tagsTask.oneway -ne 'yes'){$graphTask[$bTask]+=$aTask}
  }
 }
 $queueTask=[Collections.Generic.Queue[string]]::new()
 $queueTask.Enqueue($legTask[1]);$prevTask=@{};$prevTask[$legTask[1]]=''
 while($queueTask.Count){
  $aTask=$queueTask.Dequeue()
  if($aTask -eq $legTask[2]){break}
  foreach($bTask in $graphTask[$aTask]){
   if(!$prevTask.ContainsKey($bTask)){$prevTask[$bTask]=$aTask;$queueTask.Enqueue($bTask)}
  }
 }
 if(!$prevTask.ContainsKey($legTask[2])){throw "Sem caminho dirigido no cadastro: $($legTask[0])"}
 $pathTask=[Collections.Generic.List[string]]::new()
 $bTask=$legTask[2];$pathTask.Add($bTask)
 while($prevTask[$bTask]){$bTask=$prevTask[$bTask];$pathTask.Add($bTask)}
 $pathTask.Reverse();$coordinatesTask=@();$distanceTask=0
 foreach($idTask in $pathTask){$pTask=$nodesTask[$idTask];$coordinatesTask+=,@($pTask[1],$pTask[0])}
 for($iTask=1;$iTask -lt $pathTask.Count;$iTask++){
  $pTask=$nodesTask[$pathTask[$iTask-1]];$rTask=$nodesTask[$pathTask[$iTask]]
  $dyTask=($rTask[0]-$pTask[0])*111195
  $dxTask=($rTask[1]-$pTask[1])*111195*[math]::Cos($pTask[0]*[math]::PI/180)
  $distanceTask += [math]::Sqrt($dyTask*$dyTask+$dxTask*$dxTask)
 }
 $totalTask += $distanceTask
 $featuresTask += @{type='Feature';properties=@{ordem=$featuresTask.Count+1;rua=$legTask[0];distanciaMetros=[math]::Round($distanceTask);origem='OSM, cópia consultada no chat de simulação'};geometry=@{type='LineString';coordinates=$coordinatesTask}}
}
$outputDirectoryTask=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\docs\rotas'))
New-Item -ItemType Directory -Force -Path $outputDirectoryTask | Out-Null
$outputTask=Join-Path $outputDirectoryTask 'belem-pedreira-marco-canudos.geojson'
$resultTask=@{type='FeatureCollection';referencia=@{chat='Simular rota de coleta em Belém';bairros=@('Pedreira','Marco','Canudos');uso='Referência simulada; não é uma escala operacional';distanciaMetros=[math]::Round($totalTask);saoBras='Ligação ainda não calculada';limites='Não valida restrições de caminhões, sinalização atual, obras ou cobertura integral dos bairros'};features=$featuresTask}
[IO.File]::WriteAllText($outputTask,($resultTask | ConvertTo-Json -Depth 12))
Write-Output "Referência exportada: $($featuresTask.Count) trechos, $([math]::Round($totalTask)) metros."