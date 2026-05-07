import pandas as pd
import pymysql
from sqlalchemy import create_engine, text
from sqlalchemy.types import VARCHAR, Integer, Float, DateTime, Date
from urllib.parse import quote_plus

# ============================================
# 1. 配置数据库连接
# ============================================
DB_CONFIG = {
    'user': 'root',
    'password': '201007@Lx',
    'host': 'localhost',
    'port': 3306,
    'database': 'douyin_live'
}

print("=" * 50)
print("Step 1: 测试 MySQL 连接")
print("=" * 50)

# 先测试 pymysql 能否连接
try:
    test_conn = pymysql.connect(
        host=DB_CONFIG['host'],
        user=DB_CONFIG['user'],
        password=DB_CONFIG['password'],
        port=DB_CONFIG['port'],
        connect_timeout=5
    )
    print(f"✅ MySQL 连接成功！版本: {test_conn.get_server_info()}")
    test_conn.close()
except pymysql.err.OperationalError as e:
    print(f"❌ MySQL 连接失败: {e}")
    print("\n请检查：")
    print("1. MySQL 服务是否已启动？(在服务中查找 MySQL)")
    print("2. 按 Win+R 输入 services.msc，找到 MySQL 服务，确保状态是'正在运行'")
    print("3. 如果没安装 MySQL，请先安装：https://dev.mysql.com/downloads/installer/")
    exit()

# ============================================
# 2. 创建数据库和表
# ============================================
print("\n" + "=" * 50)
print("Step 2: 创建数据库（如果不存在）")
print("=" * 50)

connection = pymysql.connect(
    host=DB_CONFIG['host'],
    user=DB_CONFIG['user'],
    password=DB_CONFIG['password'],
    port=DB_CONFIG['port'],
    charset='utf8mb4'
)

cursor = connection.cursor()
cursor.execute(f"CREATE DATABASE IF NOT EXISTS {DB_CONFIG['database']}")
cursor.execute(f"USE {DB_CONFIG['database']}")
print(f"✅ 数据库 {DB_CONFIG['database']} 已就绪")

cursor.close()
connection.close()

# ============================================
# 3. 使用 SQLAlchemy 连接（自动处理密码中的特殊字符）
# ============================================
print("\n" + "=" * 50)
print("Step 3: 创建 SQLAlchemy 引擎")
print("=" * 50)

# 对密码进行 URL 编码（处理 @ 符号）
encoded_password = quote_plus(DB_CONFIG['password'])

DATABASE_URL = (
    f"mysql+pymysql://{DB_CONFIG['user']}:{encoded_password}"
    f"@{DB_CONFIG['host']}:{DB_CONFIG['port']}/{DB_CONFIG['database']}?charset=utf8mb4"
)

engine = create_engine(DATABASE_URL, echo=False)
print("✅ SQLAlchemy 引擎创建成功")

# ============================================
# 4. 读取清洗后的数据
# ============================================
print("\n" + "=" * 50)
print("Step 4: 读取 processed_data.csv")
print("=" * 50)

df = pd.read_csv('processed_data.csv', encoding='utf-8-sig')
print(f"✅ 读取成功：{df.shape[0]} 行, {df.shape[1]} 列")

# ============================================
# 5. 数据类型转换
# ============================================
print("\n" + "=" * 50)
print("Step 5: 数据类型转换")
print("=" * 50)

df['date_time'] = pd.to_datetime(df['date_time'])
df['date'] = pd.to_datetime(df['date'])

# 定义数据类型映射
dtype_mapping = {
    'date_time': DateTime(),
    'date': Date(),
    'hour': Integer(),
    'is_double11': Integer(),
    'UV_VALUE': Float(),
    'COMMENT_CNT': Integer(),
    'PAY_ORDER_GMV': Float(),
    'PAY_UCNT': Float(),
    'total_natural_flow': Float(),
    'total_pay_flow': Float(),
    'conversion_rate': Float(),
    'avg_gmv_per_payer': Float(),
    'interaction_rate': Float(),
    'main_flow_source': VARCHAR(50),
}

# 自然流量渠道
natural_channels = ['直播推荐', '短视频引流', '搜索', '关注', '抖音商城推荐', '个人主页&店铺&橱窗']
for channel in natural_channels:
    dtype_mapping[f'natural_{channel}'] = Float()

# 付费流量渠道
pay_channels = ['千川PC版', '千川品牌广告', '品牌广告', '小店随心推', '其他广告']
for channel in pay_channels:
    dtype_mapping[f'pay_{channel}'] = Float()

print("✅ 数据类型映射完成")

# ============================================
# 6. 导入到 MySQL
# ============================================
print("\n" + "=" * 50)
print("Step 6: 导入数据到 MySQL")
print("=" * 50)

# 如果表已存在，先删除
with engine.connect() as conn:
    try:
        conn.execute(text("DROP TABLE IF EXISTS live_flow_data"))
        conn.commit()
        print("已删除旧表")
    except:
        pass

# 导入数据
df.to_sql(
    name='live_flow_data',
    con=engine,
    if_exists='replace',
    index=False,
    dtype=dtype_mapping,
    chunksize=1000
)

print("✅ 数据导入成功！表名: live_flow_data")

# ============================================
# 7. 验证导入结果（修复版）
# ============================================
print("\n" + "=" * 50)
print("Step 7: 验证导入结果")
print("=" * 50)

with engine.connect() as conn:
    # 使用 text() 包裹 SQL 字符串
    result = conn.execute(text("SELECT COUNT(*) FROM live_flow_data"))
    count = result.fetchone()[0]
    print(f"✅ 表内数据行数: {count}")

    # 查看表结构
    result = conn.execute(text("DESCRIBE live_flow_data"))
    print("\n表结构预览（前10列）:")
    for i, row in enumerate(result):
        if i < 10:
            print(f"  {row[0]:<25} {row[1]:<15} {row[2]:<5}")

    # 查看数据样本
    result = conn.execute(text("SELECT date, UV_VALUE, PAY_UCNT, PAY_ORDER_GMV FROM live_flow_data LIMIT 5"))
    print("\n数据样本（前5行）:")
    for row in result:
        print(f"  {row[0]} | UV: {row[1]:>6.0f} | 支付人数: {row[2]:>5.0f} | GMV: {row[3]:>10.0f}")

print("\n" + "=" * 50)
print("✅ 所有操作完成！")
print("=" * 50)
print("\n下一步：打开 MySQL Workbench 或 DBeaver，执行 SQL 分析查询")
print("连接信息：")
print(f"  主机: {DB_CONFIG['host']}")
print(f"  端口: {DB_CONFIG['port']}")
print(f"  用户名: {DB_CONFIG['user']}")
print(f"  密码: {DB_CONFIG['password']}")
print(f"  数据库: {DB_CONFIG['database']}")