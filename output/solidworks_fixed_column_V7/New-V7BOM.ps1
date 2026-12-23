$root=$PSScriptRoot
$items=[Collections.Generic.List[object]]::new()
function Add-Bom($cad,$number,$brand,$spec,[int]$qty,$status){
 $items.Add([pscustomobject]@{'CAD编号'=$cad;'订货号或规格'=$number;'品牌或材料'=$brand;'关键接口'=$spec;'整机数量'=$qty;'状态'=$status})
}
$lines=Get-Content -LiteralPath (Join-Path $root 'Audit/Reuse.tsv')
foreach($group in ($lines | ForEach-Object { ,($_ -split "`t") } | Group-Object {$_.Item(1)})){
 $first=$group.Group[0];$cad=($group.Group | ForEach-Object {$_[0]}) -join ' / '
 $spec=($group.Group | ForEach-Object {$_[3]} | Select-Object -Unique) -join ' / '
 $qty=2*$group.Count
 if($first[1] -match 'R20-10K4'){$qty=2}
 Add-Bom $cad $first[1] $first[2] $spec $qty $first[6]
}
$new=Get-Content -LiteralPath (Join-Path $root 'Audit/New_Parts.tsv'),(Join-Path $root 'Audit/Shared.tsv')
foreach($group in ($new | ForEach-Object { ,($_ -split "`t") } | Group-Object {$_.Item(1)})){
 $first=$group.Group[0];$cad=($group.Group | ForEach-Object {$_[0]}) -join ' / '
 Add-Bom $cad $first[1] $first[2] $first[3] ([int](($group.Group | ForEach-Object {[int]$_[4]})|Measure-Object -Sum).Sum) $first[6]
}
Add-Bom '电控' 'ASD-B3-0721-L' 'Delta' '配 750 W；RS1 无抱闸' 2 '沿用 V5 候选'
Add-Bom '底座/法兰' 'M12 螺栓' '标准件' 'Ø14 孔，长度和等级待定' 12 '概念接口'
Add-Bom '底座/法兰' 'Ø10 定位销' '标准件' 'V6 孔位受驱动窗影响，复核孔系' 4 '冻结'
Add-Bom '正背跨板' 'M10 紧固件' '标准件' '正面24及背面16，管壁方案待定' 40 '概念接口'
Add-Bom '滑槽' 'M5 导轨安装紧固件' '标准件' '每根6套，长度待定' 12 '概念接口'
$items | Export-Csv -LiteralPath (Join-Path $root 'V7_BOM采购选型清单.csv') -Encoding utf8BOM -NoTypeInformation
$md=@('# V7 工程采购 BOM','','数量以一套背靠背双柱为基准。目录候选、紧固件和制造件均按工程评审状态记录。','','| CAD 编号 | 订货号或规格 | 品牌或材料 | 关键接口 | 整机数量 | 状态 |','|---|---|---|---|---:|---|')
$md+=foreach($row in $items){'| '+(($row.PSObject.Properties.Value | ForEach-Object { ([string]$_).Replace('|','/') }) -join ' | ')+' |'}
$md | Set-Content -LiteralPath (Join-Path $root 'V7_BOM采购选型清单.md') -Encoding utf8


