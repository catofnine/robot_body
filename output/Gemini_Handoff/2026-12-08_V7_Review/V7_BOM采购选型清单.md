# V7 工程采购 BOM

数量以一套背靠背双柱为基准。目录候选、紧固件和制造件均按工程评审状态记录。

| CAD 编号 | 订货号或规格 | 品牌或材料 | 关键接口 | 整机数量 | 状态 |
|---|---|---|---|---:|---|
| V7_07_Block_Lower_Left / V7_08_Block_Upper_Left / V7_09_Block_Lower_Right / V7_10_Block_Upper_Right | HGH20CA-ZA-H-ZZ | HIWIN | 44x77.5; H30; 32x36 M5 | 8 | Catalogue envelope; raceway and preload not represented |
| V7_03_Rail_Left / V7_04_Rail_Right | HGR20R-1200-H | HIWIN | 20x17.5x1200; P60 E30 specified cut; 20x M5 fitting | 4 | Catalogue envelope; E30 special cut to confirm |
| V7_20_Fall_Arrestor_Left / V7_20_Fall_Arrestor_Right | MKS2001A + PM20-6 | Zimmer | 44x55 trial with 3.5-mm rail-seat stand-off assumption | 4 | Assumed clearance, not verified vendor geometry; static-only candidate |
| V7_06_Carrier | V5-06 7075-T6 | 7075-T6 | 166x20x390; four 32x36 block patterns; brake holes pending actual drawing | 2 | Geometry verified |
| V7_12_Torso_Interface | V5-12 7075-T6 | 7075-T6 | 166x20x200; XI1305 PCD110 pilot and 6xM6 shell provision | 2 | Locator, clocking and plug clearance subject to STEP audit |
| V7_XI1305_Single | XI1305 | UFactory | xArm 6; official STEP; five D5.5 mounting bores PCD110 | 2 | Vendor 3D reference |
| V7_33_Timing_Pulley_Motor_L / V7_33_Timing_Pulley_Motor_R | 30-5M-15 Motor | Supplier TBD | OD46.6 x22; bore 19.1; teeth simplified | 2 | Confirm fit/key/overhung load |
| V7_33_Timing_Pulley_Screw_L / V7_33_Timing_Pulley_Screw_R | 30-5M-15 Screw | Supplier TBD | OD46.6 x22; bore 12.1; teeth simplified | 2 | Confirm fit/key/overhung load |
| V7_34_Timing_Belt_L / V7_34_Timing_Belt_R | 415-5M-15 | Gates candidate | 83 teeth; fit envelope at C132; set C132.5 at ideal pitch | 2 | No tooth/pretension simulation |
| V7_14_Bearing_BF15 | BF15 | Supplier TBD | 70x60x22; upper floating; Z1265-1287 | 2 | Envelope / confirm float and retention |
| V7_14_Bearing_BK15 | BK15 | Supplier TBD | 70x60x30; lower fixed; Z65-95 | 2 | Envelope / confirm thrust and preload |
| V7_19_Servo_Motor_L / V7_19_Servo_Motor_R | ECM-B3M-C20807RS1 | Delta | Root inverted 80 square; shaft D19; connector omitted | 2 | RS1 as specified; no holding brake; release pending |
| V7_21_Poly_Buffer_Lower_Left / V7_21_Poly_Buffer_Lower_Right / V7_21_Poly_Buffer_Upper_Left / V7_21_Poly_Buffer_Upper_Right | GELSMR20 | MISUMI candidate | D20x20 envelope | 8 | Legacy placeholder / retest sizing |
| V7_05_Screw | R20-10 custom L1262 | HIWIN candidate | Z30-1292; D12 lower pulley land; D15 bearing journals | 2 | End drawing and full active thread length require supplier confirmation |
| V7_11_Nut | R20-10K4-FSCEW | HIWIN | D36/D58, shifted 2 mm | 2 | Supplier envelope |
| V7_02_Column | S355NH 160x160x10 L1300 | EN 10210 | 18 x 1.30 nut sweep relief Z349-968 | 2 | Modified; verify minimum wall and fatigue |
| V7_01_Unified_Base | V6-01 | Q355B | 520x360x20; D14x12 D10x4 | 1 | Geometry verified |
| V7_15_Outer_Gusset_FrontL / V7_15_Outer_Gusset_FrontR / V7_15_Outer_Gusset_RearL / V7_15_Outer_Gusset_RearR | V6-15A | Q355B | 60x140x10 | 4 | Geometry verified |
| V7_25_Front_Tie_Plate_380 / V7_25_Front_Tie_Plate_820 | V6-25 | Q355B | 320x16x140; 12 D11; 4 M8 pilots | 2 | Geometry verified |
| V7_26_Rear_Tie_Base | V6-26 | Q355B | 320x12x750; 16 D11; 12 M5 pilots | 1 | Geometry verified |
| V7_28_Rear_Slide_Track_L | V6-28L | 6061-T6 | C32x20 L650 mouth16 wall3; right 11 slots | 1 | Geometry verified |
| V7_28_Rear_Slide_Track_R | V6-28R | 6061-T6 | C32x20 L650 mouth16 wall3; right 11 slots | 1 | Geometry verified |
| V7_29_Panel_Carriage | V6-29 | 7075-T6 / POM | VESA100; 15deg; POM shoe envelopes | 1 | Geometry verified |
| V7_30_Control_Panel | V6-30 | Supplier TBD | 280x28x190 VESA100; 15deg | 1 | Concept envelope |
| V7_31_Panel_Lock_Pin | V6-31 | Stainless candidate | D8 effective engagement; slot width8.5; retract for travel | 1 | Geometry verified |
| V7_13_Unified_Flange | V7-13 | Q355B | V6 with shallow belt trench and through pockets at feet | 1 | Flange edge/sockets and anchoring require redesign review |
| V7_15_Outer_Gusset_SideL / V7_15_Outer_Gusset_SideR | V7-15 | Q355B | Root-drive cope relief; verify revised toe support | 2 | Check weld and retain support at trial assembly |
| V7_17_Nut_Bracket | V7-17 | Q355B | R20 centered on +/-188; carrier face preserved | 2 | Geometry verified |
| V7_27_Top_Bridge_Plate | V7-27 | Q355B | 340x180x20; grid 4x2 P80x60; D6.8 blind pilots | 1 | Geometry verified |
| V7_31_Root_Bearing_Pedestal_L / V7_31_Root_Bearing_Pedestal_R | V7-31 | Q355B | 45 mm portal; Y belt passage under top plate | 2 | Geometry verified |
| V7_32_Root_Motor_Mount_L / V7_32_Root_Motor_Mount_R | V7-32 | Q355B | Z20-65; relieved D70 pilot and 4 slotted D6.6; Y +/-3 | 2 | Geometry verified |
| V7_35_Timing_Guard_L / V7_35_Timing_Guard_R | V7-35 | Sheet steel candidate | Midspan removable cover envelope | 2 | End shielding and fastener details open |
| V7_36_Upper_Float_Seat | V7-36 | Q355B | Upper bearing cap bracket; hollow D18 | 2 | Geometry verified |
| 电控 | ASD-B3-0721-L | Delta | 配 750 W；RS1 无抱闸 | 2 | 沿用 V5 候选 |
| 底座/法兰 | M12 螺栓 | 标准件 | Ø14 孔，长度和等级待定 | 12 | 概念接口 |
| 底座/法兰 | Ø10 定位销 | 标准件 | V6 孔位受驱动窗影响，复核孔系 | 4 | 冻结 |
| 正背跨板 | M10 紧固件 | 标准件 | 正面24及背面16，管壁方案待定 | 40 | 概念接口 |
| 滑槽 | M5 导轨安装紧固件 | 标准件 | 每根6套，长度待定 | 12 | 概念接口 |
