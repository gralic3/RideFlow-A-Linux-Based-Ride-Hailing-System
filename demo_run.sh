#!/bin/bash
#================================================================
# 演示模式 - 在 Windows / Git-Bash 或非 Linux 环境直接跑出"截图"
# 用途: 评分时老师不需要真 Linux 也能看到运行结果
# 真实环境: 在 Linux 上跑 init_env.sh + netcar.sh
#================================================================

# 直接调用 netcar.sh 的子进程 + 自动化输入(不是 source)
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# 干净环境:每次跑之前清空数据 + 日志
DEMO_DIR="${HOME}/netcar/demo_state"
rm -rf "${DEMO_DIR}"
mkdir -p "${DEMO_DIR}/log" "${DEMO_DIR}/data"

# 改写 netcar.sh 的默认目录 + 删掉入口 main_menu
SCRIPT="${SCRIPT_DIR}/netcar.sh"
TMP="/tmp/netcar_demo_$$.sh"
sed -e '/^# ---------- 入口 ----------$/,$d' "${SCRIPT}" > "${TMP}"
# 追加入口
printf '\nmain_menu\n' >> "${TMP}"

# 用 NETCAR_ROOT 注入路径(避免在非 Linux 平台下 fallback)
export NETCAR_ROOT="${DEMO_DIR}"

# 用户1发 2 单 + 司机接 1 单 + 管理员增删查
(
echo "1"                # 1=乘客登录
echo "user1"            # 乘客账号
echo "1"                # 发布订单
echo "图书馆"           # 出发地
echo "体育馆"           # 目的地
echo "13800000001"      # 电话
echo ""                 # 暂停
echo "1"                # 再发一单
echo "南门"
echo "北门"
echo "13800000001"
echo ""
echo "2"                # 查看个人订单
echo ""
echo "3"                # 查看个人账号
echo ""
echo "4"                # 退出乘客
echo "2"                # 司机登录
echo "driver1"          # 司机账号
echo "1"                # 看待接单
echo ""
echo "2"                # 接单
echo "1001"             # 订单号
echo ""
echo "3"                # 接单记录
echo ""
echo "4"                # 司机个人信息
echo ""
echo "5"                # 退出司机
echo "3"                # 管理员登录
echo "admin"
echo "1"                # 新增司机
echo "driver4"
echo ""
echo "2"                # 删除司机
echo "driver4"
echo ""
echo "3"                # 全部用户
echo ""
echo "4"                # 全部订单
echo ""
echo "5"                # 退出
echo "4"                # 退出主菜单
) | bash "${TMP}" 2>&1 | sed 's/\x1b\[[0-9;]*[mK]//g' | tee /tmp/demo_output.txt
rm -f "${TMP}"

echo ""
echo "==================== 演示结束 ===================="
echo "订单数据已写入 ${DEMO_DIR}/data/orders.db"
echo "日志数据已写入 ${DEMO_DIR}/log/order_log.log"
echo
echo "--- 最终订单 ---"
cat "${DEMO_DIR}/data/orders.db"
echo
echo "--- 最终日志 ---"
cat "${DEMO_DIR}/log/order_log.log"
