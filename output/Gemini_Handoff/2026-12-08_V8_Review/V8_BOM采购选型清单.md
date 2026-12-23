# V8 工程采购 BOM

数量以一套背靠背双柱为基准。目录候选、紧固件和制造件均按工程评审状态记录。

| CAD 编号 | 订货号或规格 | 品牌或材料 | 关键接口 | 整机数量 | 状态 |
|---|---|---|---|---:|---|
| V8_14_Bearing_BF15 | BF15 | Supplier TBD | 70x60x22; upper floating; Z1265-1287 | 2 | Envelope / confirm float and retention |
| V8_14_Bearing_BK15 | BK15 | Supplier TBD | 70x60x30; lower fixed; Z65-95 | 2 | Envelope / confirm thrust and preload |
| V8_21_Poly_Buffer_Lower_Left / V8_21_Poly_Buffer_Lower_Right / V8_21_Poly_Buffer_Upper_Left / V8_21_Poly_Buffer_Upper_Right | GELSMR20 | MISUMI candidate | D20x20 envelope | 8 | Legacy placeholder / retest sizing |
| V8_07_Block_Lower_Left / V8_08_Block_Upper_Left / V8_09_Block_Lower_Right / V8_10_Block_Upper_Right | HGH20CA-ZA-H-ZZ | HIWIN | 44x77.5; H30; 32x36 M5 | 8 | Catalogue envelope; raceway and preload not represented |
| V8_03_Rail_Left / V8_04_Rail_Right | HGR20R-1200-H | HIWIN | 20x17.5x1200; P60 E30 specified cut; 20x M5 fitting | 4 | Catalogue envelope; E30 special cut to confirm |
| V8_20_Fall_Arrestor_Left / V8_20_Fall_Arrestor_Right | MKS2001A + PM20-6 | Zimmer | 44x55 trial with 3.5-mm rail-seat stand-off assumption | 4 | Assumed clearance, not verified vendor geometry; static-only candidate |
| V8_05_Screw | R20-10 custom L1262 | HIWIN candidate | Z30-1292; D12 lower pulley land; D15 bearing journals | 2 | End drawing and full active thread length require supplier confirmation |
| V8_11_Nut | R20-10K4-FSCEW | HIWIN | D36/D58, shifted 2 mm | 2 | Supplier envelope |
| V8_17_Nut_Bracket | V7-17 | Q355B | R20 centered on +/-188; carrier face preserved | 2 | Geometry verified |
| V8_36_Upper_Float_Seat | V7-36 | Q355B | Upper bearing cap bracket; hollow D18 | 2 | Geometry verified |
| V8_XI1305_Single | XI1305 | UFactory | xArm 6; official STEP; five D5.5 mounting bores PCD110 | 2 | Vendor 3D reference |
| V8_33_Timing_Pulley_Motor_L / V8_33_Timing_Pulley_Motor_R | 30-5M-15 Motor | Supplier TBD | OD46.6 x22; bore 19.1; teeth simplified | 2 | Confirm fit/key/overhung load |
| V8_33_Timing_Pulley_Screw_L / V8_33_Timing_Pulley_Screw_R | 30-5M-15 Screw | Supplier TBD | OD46.6 x22; bore 12.1; teeth simplified | 2 | Confirm fit/key/overhung load |
| V8_34_Timing_Belt_L / V8_34_Timing_Belt_R | 415-5M-15 | Gates candidate | 83 teeth; fit envelope at C132; set C132.5 at ideal pitch | 2 | No tooth/pretension simulation |
| V8_19_Servo_Motor_L / V8_19_Servo_Motor_R | ECM-B3M-C20807RS1 | Delta | Root inverted 80 square; shaft D19; connector omitted | 2 | RS1 as specified; no holding brake; release pending |
| V8_38_Adjusting_Screw_L / V8_38_Adjusting_Screw_R | M8x22 | ISO 4026 candidate | Minor geometry envelope; adjust at locking torque | 2 | Manufacturing length and tip style pending |
| V8_02_Column_L / V8_02_Column_R | S355NH SHS 160x160x10 L1300 | EN 10210 | Thread and dowel bores; internal machined top seat weld envelope | 2 | Local native transform: use V7 side-specific rotation |
| V8_15_Outer_Gusset_FrontL / V8_15_Outer_Gusset_FrontR / V8_15_Outer_Gusset_RearL / V8_15_Outer_Gusset_RearR | V6-15A | Q355B | 60x140x10 | 4 | Geometry verified |
| V8_30_Control_Panel | V6-30 | Supplier TBD | 280x28x190 VESA100; 15deg | 1 | Concept envelope |
| V8_31_Panel_Lock_Pin | V6-31 | Stainless candidate | D8 effective engagement; slot width8.5; retract for travel | 1 | Geometry verified |
| V8_15_Outer_Gusset_SideL / V8_15_Outer_Gusset_SideR | V7-15 | Q355B | Root-drive cope relief; verify revised toe support | 2 | Check weld and retain support at trial assembly |
| V8_31_Root_Bearing_Pedestal_L / V8_31_Root_Bearing_Pedestal_R | V7-31 | Q355B | 45 mm portal; Y belt passage under top plate | 2 | Geometry verified |
| V8_35_Timing_Guard_L / V8_35_Timing_Guard_R | V7-35 | Sheet steel candidate | Midspan removable cover envelope | 2 | End shielding and fastener details open |
| V8_01_Unified_Base | V8-01 | Q355B | 12x M12 pilot D10.2 depth16; four D10 H7; eight motor M8 pilots | 1 | Geometry verified |
| V8_06_Carrier | V8-06 | 7075-T6 | 8x M8 pilots; two D8 dowel bores | 2 | Geometry verified |
| V8_12_Torso_Interface | V8-12 | 7075-T6 | 8x D9 CSK; 2x D8 H7; XI1305 5x M5 depth12 | 2 | Geometry verified |
| V8_13_Unified_Flange_RevA | V8-13 | Q355B | 12x D13.5 CSK D27.2; four D10 H7; access and striker end relief | 1 | Geometry verified |
| V8_25_Front_Tie_Plate_380 / V8_25_Front_Tie_Plate_820 | V8-25 | Q355B | 12x D9 CSK, two D8 H7, four M8 expansion | 2 | Geometry verified |
| V8_26_Rear_Tie_Base | V8-26 | Q355B | 16x D9 CSK; two D8 H7; 12 M6 pilots | 1 | Geometry verified |
| V8_27_Top_Bridge_Plate | V8-27 | Q355B | Original 8x M8 optical grid plus 8x D9 CSK and 2x D8 H7 | 1 | Geometry verified |
| V8_28_Rear_Slide_Track_L | V8-28L | 6061-T6 | M6 CSK, removable POM liners | 1 | Backer floor relief around CSK transition |
| V8_28_Rear_Slide_Track_R | V8-28R | 6061-T6 | M6 CSK, removable POM liners | 1 | Backer floor relief around CSK transition |
| V8_29_Panel_Carriage | V8-29 | 7075-T6 | Shoes relieved to Y98.15; liner outer plane Y98 | 1 | Geometry verified |
| V8_32_Root_Motor_Mount_L / V8_32_Root_Motor_Mount_R | V8-32 | Q355B | 4x D9x15 slots at foot; reinforced striker face Y166.5 | 2 | Geometry verified |
| V8_35_Tensioner_Block_L / V8_35_Tensioner_Block_R | V8-35 | Q355B | 40x16x25; M8 horizontal pilot; dual M6 anchor | 2 | Rear overhang 6 mm; mounting footprint retained |
| V8_36_POM_Wear_Strip_L1 / V8_36_POM_Wear_Strip_L2 / V8_36_POM_Wear_Strip_R1 / V8_36_POM_Wear_Strip_R2 | V8-36 | POM | 12.8x3x650; N83; positive Y clearance 0.15 | 4 | Geometry verified |
| 电控 | ASD-B3-0721-L | Delta | 配 750 W；RS1 无抱闸 | 2 | 沿用 V5 候选 |
| 底座法兰 | ISO 10642 M12×30 10.9 候选 | 标准紧固件 | Ø13.5／90° Ø27.2；初算啮合14，确认沉入量和扭矩 | 12 | 采购待回签 |
| 底座法兰 | Ø10 圆柱销 | 标准定位销 | 双配合面 H7 标注；长度和销公差待定 | 4 | 配铰后定 |
| 顶桥板 | ISO 10642 M8×30 10.9 候选 | 标准紧固件 | 每柱4颗；12厚内顶板 | 8 | 复核有效牙 |
| 顶桥板 | Ø8 圆柱销 | 标准定位销 | 一柱一销；H7 | 2 | 回签配合 |
| 正背跨板 | ISO 10642 M8 内六角沉头 | 标准紧固件 | 正面24及背面16；长度分别确认 | 40 | 复核方管壁承载 |
| 正背跨板 | Ø8 圆柱销 | 标准定位销 | 正面4及背面2；H7 | 6 | 回签配合 |
| 承载板与接口板 | ISO 10642 M8×30 候选 | 标准紧固件 | 每侧8颗；局部 M8 底孔深16 | 16 | 复核铝件牙强度 |
| 承载板与接口板 | Ø8 圆柱销 | 标准定位销 | 每侧2颗；H7 | 4 | 回签配合 |
| XI1305 法兰 | M5 内六角紧固件 | 标准紧固件 | 每侧5颗；接口板底孔深12 | 10 | 按厂家定牙长 |
| 张紧挡块 | M6 内六角 | 标准紧固件 | 每块2颗；后缘固定 | 4 | 长度待核 |
| 电机座底脚 | M8 螺钉与垫片 | 标准紧固件 | 每座4颗；Ø9×15长孔 | 8 | 复核防滑移 |
| 背面滑槽 | ISO 10642 M6 沉头 | 标准紧固件 | 每根6套；背板让位0.8 mm | 12 | 校验齐平 |
