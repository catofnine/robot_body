from pathlib import Path as P
import hashlib,json,shutil
src=['V8_FEA_4Gusset_Report.md','V8_FEA_4Gusset_Results.json','FEA_4Gusset_Mode1.png','Idealized_4G.step','balance.json','step_check.json','signed_receipt.json']
dst=P('To_Gemini')
dst.mkdir(exist_ok=True)
for name in src:
 p=P(name)
 q=dst/name
 if not q.exists():shutil.copyfile(p,q)
 assert p.read_bytes()==q.read_bytes()
(dst/'Gemini交接说明.md').write_text("""# V8 四筋方案复审

先读 V8_FEA_4Gusset_Report.md 与 V8_FEA_4Gusset_Results.json。核对 LC1 侧伸、LC2 前伸制动的分材料 FoS 和五点光学倾角，再看前两阶的方向质量参与率和瑞利偏差。balance.json 提供实际支反力。正式静力算例为 FG_S1 和 FG_S2，首轮反向结果未参与验收。signed_receipt.json 仅为仿真任务回执。

Idealized_4G.step 仅供核对仿真几何，禁止用于加工。四筋模型中有刚性连接代理件及假定地脚，峰值位于支承代理体。需复核真实安装刚度、焊缝、DIC 隔振及屏幕背架材料差异。LC3 与 LC4 未复算。

制造总装签核请另附 V8_Manufacturing_Release 下 V8_外协发图说明_2_2.md。若未附单独的四筋总装重开干涉记录，不应认定原生签核已完成。只限框架询价，严禁下料。
""",encoding='utf8')
print(len(list(dst.iterdir())),dst.resolve())
