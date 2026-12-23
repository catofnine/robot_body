$root=$PSScriptRoot
$items=[Collections.Generic.List[object]]::new()
function Add-Bom($cad,$number,$brand,$spec,[int]$qty,$status){
 $items.Add([pscustomobject]@{'CAD编号'=$cad;'订货号或规格'=$number;'品牌或材料'=$brand;'关键接口'=$spec;'整机数量'=$qty;'状态'=$status})
}
$lines=Get-Content -LiteralPath (Join-Path $root 'Audit/Reuse.tsv'),(Join-Path $root 'Audit/Extra_Local.tsv')
foreach($group in ($lines | ForEach-Object { ,($_ -split "`t") } | Group-Object {$_.Item(1)})){
 $first=$group.Group[0];$cad=($group.Group | ForEach-Object {$_[0]}) -join ' / '
 $spec=($group.Group | ForEach-Object {$_[3]} | Select-Object -Unique) -join ' / '
 $qty=2*$group.Count
 if($first[1] -match 'R20-10K4'){$qty=2}
 Add-Bom $cad $first[1] $first[2] $spec $qty $first[6]
}
$new=Get-Content -LiteralPath (Join-Path $root 'Audit/New_Parts.tsv'),(Join-Path $root 'Audit/Shared.tsv'),(Join-Path $root 'Audit/Extra_Global.tsv')
foreach($group in ($new | ForEach-Object { ,($_ -split "`t") } | Group-Object {$_.Item(1)})){
 $first=$group.Group[0];$cad=($group.Group | ForEach-Object {$_[0]}) -join ' / '
 Add-Bom $cad $first[1] $first[2] $first[3] ([int](($group.Group | ForEach-Object {[int]$_[4]})|Measure-Object -Sum).Sum) $first[6]
}
Add-Bom '电控' 'ASD-B3-0721-L' 'Delta' '配 750 W；RS1 无抱闸' 2 '沿用 V5 候选'
Add-Bom '底座法兰' 'ISO 10642 M12×30 10.9 候选' '标准紧固件' 'Ø13.5／90° Ø27.2；初算啮合14，确认沉入量和扭矩' 12 '采购待回签'
Add-Bom '底座法兰' 'Ø10 圆柱销' '标准定位销' '双配合面 H7 标注；长度和销公差待定' 4 '配铰后定'
Add-Bom '顶桥板' 'ISO 10642 M8×30 10.9 候选' '标准紧固件' '每柱4颗；12厚内顶板' 8 '复核有效牙'
Add-Bom '顶桥板' 'Ø8 圆柱销' '标准定位销' '一柱一销；H7' 2 '回签配合'
Add-Bom '正背跨板' 'ISO 10642 M8 内六角沉头' '标准紧固件' '正面24及背面16；长度分别确认' 40 '复核方管壁承载'
Add-Bom '正背跨板' 'Ø8 圆柱销' '标准定位销' '正面4及背面2；H7' 6 '回签配合'
Add-Bom '承载板与接口板' 'ISO 10642 M8×30 候选' '标准紧固件' '每侧8颗；局部 M8 底孔深16' 16 '复核铝件牙强度'
Add-Bom '承载板与接口板' 'Ø8 圆柱销' '标准定位销' '每侧2颗；H7' 4 '回签配合'
Add-Bom 'XI1305 法兰' 'M5 内六角紧固件' '标准紧固件' '每侧5颗；接口板底孔深12' 10 '按厂家定牙长'
Add-Bom '张紧挡块' 'M6 内六角' '标准紧固件' '每块2颗；后缘固定' 4 '长度待核'
Add-Bom '电机座底脚' 'M8 螺钉与垫片' '标准紧固件' '每座4颗；Ø9×15长孔' 8 '复核防滑移'
Add-Bom '背面滑槽' 'ISO 10642 M6 沉头' '标准紧固件' '每根6套；背板让位0.8 mm' 12 '校验齐平'
$items | Export-Csv -LiteralPath (Join-Path $root 'V8_BOM采购选型清单.csv') -Encoding utf8BOM -NoTypeInformation
$md=@('# V8 工程采购 BOM','','数量以一套背靠背双柱为基准。目录候选、紧固件和制造件均按工程评审状态记录。','','| CAD 编号 | 订货号或规格 | 品牌或材料 | 关键接口 | 整机数量 | 状态 |','|---|---|---|---|---:|---|')
$md+=foreach($row in $items){'| '+(($row.PSObject.Properties.Value | ForEach-Object { ([string]$_).Replace('|','/') }) -join ' | ')+' |'}
$md | Set-Content -LiteralPath (Join-Path $root 'V8_BOM采购选型清单.md') -Encoding utf8



