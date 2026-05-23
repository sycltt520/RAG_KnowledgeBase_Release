================================================
  RAG 智能知识库系统 - 接收者必读
================================================

【重要】解压前必须先解除 Windows 文件锁定！

如果收到的是一个 .zip 压缩包，Windows 会自动将所有文件标记为
"来自 Internet"，阻止程序运行。

=== 正确操作步骤 ===

方法 A（推荐）:
  1. 右键点击 ZIP 文件 → 属性
  2. 如果看到 "解除锁定" 复选框 → 勾选 → 确定
  3. 然后再解压 ZIP
  4. 进入解压后的文件夹，双击 "启动.bat"

方法 B:
  1. 先解压 ZIP
  2. 进入解压后的 RAGServer 文件夹
  3. 双击 "诊断.bat"（会自动解除锁定并诊断问题）
  4. 诊断通过后，运行启动.bat

=== 系统要求 ===

- Windows 10 / 11 64位
- 端口 8000 和 8080 未被占用
- 必须安装 VC++ 2015-2022 Redistributable (x64)
  下载: https://aka.ms/vs/17/release/vc_redist.x64.exe
- 如果杀软报警，请务必在杀软中添加信任/白名单！
  （360、腾讯管家、火绒、Windows Defender 都会拦截）

=== 默认账号 ===

  管理员:  admin    / admin123
  学生:    student  / student123
  教师:    teacher  / teacher123

=== 常见问题 ===

Q: 双击 exe 没反应？
A: 文件被 Windows 锁定了。运行 "诊断.bat" 会自动解锁。
   或手动右键每个 exe → 属性 → 解除锁定。

Q: 浏览器打开后是空白页/无法连接？
A: 等待几秒刷新。如果仍然不行，运行 "诊断.bat" 查看具体错误。
   常见原因：端口被占用、杀软拦截、_internal 文件夹缺失。

Q: 提示"缺少 python313.dll" 或类似错误？
A: _internal 文件夹没有和 exe 放在一起。请确保完整解压了 ZIP 包。

Q: 注册/登录失败？
A: 数据库文件 rag_kb.db 可能损坏或缺失。联系发送者重新获取。

Q: 杀毒软件报警？
A: 这是 PyInstaller 打包的 Python 程序，属于误报。
   请在杀毒软件中添加此文件夹为信任区。

=== 文件结构（解压后应有的样子）===

RAG_KnowledgeBase_Release/
├── 启动.bat              ← 双击启动
├── README_接收者必读.txt
└── RAGServer/
    ├── RAGServer.exe      ← 后端服务 (端口8000)
    ├── fix_proxy.exe      ← 代理服务 (端口8080)
    ├── rag_kb.db          ← 数据库 (必须)
    ├── 诊断.bat            ← 故障诊断工具
    ├── _internal/         ← Python运行环境 (必须, ~200MB)
    ├── chroma_data/       ← 向量检索数据 (必须)
    └── uploads/           ← 文档上传目录
