#!/bin/bash
#================================================================
# 网约车平台 - Linux 环境初始化(对应试卷"实验步骤 (1)")
# 用法: sudo bash init_env.sh
# 评分点 10 分:目录 + 用户组 + crontab
#================================================================

set -e
SYS_DIR="/opt/netcar"
LOG_DIR="${SYS_DIR}/log"
DATA_DIR="${SYS_DIR}/data"

# A. pwd
echo "===== 当前工作目录 ====="
pwd

# B. cd /opt
cd /opt
echo "===== 已切换到 /opt ====="
pwd

# C. mkdir
mkdir -p "${SYS_DIR}" "${LOG_DIR}" "${DATA_DIR}"
chmod 755 "${SYS_DIR}"
echo "===== 已创建 ${SYS_DIR} ====="
ls -ld "${SYS_DIR}"

# D. 创建用户组 + 用户(3 乘客 / 3 司机 / 1 管理员)
for g in passenger driver admin; do
    groupadd -f "${g}"
done
echo "===== 用户组 ====="
getent group passenger driver admin

# 创建用户(已存在则跳过)
create_user(){
    local u="$1" g="$2"
    if id "${u}" &>/dev/null; then
        echo "用户 ${u} 已存在,跳过"
    else
        useradd -m -g "${g}" -s /bin/bash "${u}"
        echo "已创建用户 ${u} 加入组 ${g}"
    fi
}
create_user user1   passenger
create_user user2   passenger
create_user user3   passenger
create_user driver1 driver
create_user driver2 driver
create_user driver3 driver
create_user admin   admin
echo "===== 用户列表 ====="
getent passwd | awk -F: '$1~/^(user[123]|driver[123]|admin)$/'

# 限权:仅 admin 可写系统数据
chown -R admin:admin "${SYS_DIR}"
chmod 750 "${SYS_DIR}"
chmod 770 "${LOG_DIR}"

# E. crontab 每天 14:00 统计当日订单 + 登录用户,写入日志
CRON_CMD="0 14 * * * /bin/bash ${SYS_DIR}/daily_stat.sh >> ${LOG_DIR}/order_log.log 2>&1"
cat > /tmp/netcar_cron <<EOF
# 网约车平台每日 14:00 自动统计(广东科技学院 Linux 大作业)
${CRON_CMD}
EOF
crontab /tmp/netcar_cron
rm -f /tmp/netcar_cron
echo "===== crontab 已设置 ====="
crontab -l | grep -v '^#' | grep -v '^$'

# 写一个 daily_stat.sh(供 crontab 调用)
cat > "${SYS_DIR}/daily_stat.sh" <<'EOS'
#!/bin/bash
TS=$(date "+%Y-%m-%d %H:%M:%S")
ORDERS=/opt/netcar/data/orders.db
echo "===== [${TS}] 网约车系统每日统计 =====" >> /opt/netcar/log/order_log.log
echo "今日新订单数:$(awk -F'|' -v d="$(date +%Y-%m-%d)" '$6 ~ d' ${ORDERS} | wc -l)" >> /opt/netcar/log/order_log.log
echo "累计订单总数:$(wc -l < ${ORDERS})" >> /opt/netcar/log/order_log.log
echo "当前登录用户:$(who | awk '{print $1}' | sort -u | tr '\n' ' ')" >> /opt/netcar/log/order_log.log
echo "" >> /opt/netcar/log/order_log.log
EOS
chmod +x "${SYS_DIR}/daily_stat.sh"
echo "===== 初始化完成 ====="
echo "请使用 'sudo bash /opt/netcar/netcar.sh' 启动系统"
