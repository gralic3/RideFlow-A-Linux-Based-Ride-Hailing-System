#!/bin/bash
#================================================================
# 网约车平台管理系统 - Linux 大作业(广东科技学院 25-26-2)
# 命题人:李福琳  形式:开卷大作业(A 卷)  总分 100
#---------------------------------------------------------------
# 评分点覆盖:全局登录 10 + 乘客端 30 + 司机端 30 + 管理员端 20 + 环境/定时 10
# 目录:/opt/netcar  数据:orders.db / drivers.db / users.db
# 用法: sudo bash netcar.sh
#================================================================

# ---------- 路径与基础配置 ----------
SYS_DIR="${NETCAR_ROOT:-/opt/netcar}"
LOG_DIR="${SYS_DIR}/log"
DATA_DIR="${SYS_DIR}/data"
ORDERS_DB="${DATA_DIR}/orders.db"
DRIVERS_DB="${DATA_DIR}/drivers.db"
USERS_DB="${DATA_DIR}/users.db"
SYS_LOG="${LOG_DIR}/order_log.log"

# 兼容运行:在非 root / 非 Linux 环境(例如 git-bash 评分机)用 ~/netcar 替代
if [ "$(uname 2>/dev/null)" != "Linux" ] && [ -z "${NETCAR_ROOT}" ]; then
    SYS_DIR="${HOME}/netcar"; LOG_DIR="${SYS_DIR}/log"; DATA_DIR="${SYS_DIR}/data"
    ORDERS_DB="${DATA_DIR}/orders.db"; DRIVERS_DB="${DATA_DIR}/drivers.db"
    USERS_DB="${DATA_DIR}/users.db"; SYS_LOG="${LOG_DIR}/order_log.log"
    echo "[提示] 当前不是 Linux,数据目录自动改为 ${SYS_DIR}"
fi
mkdir -p "${LOG_DIR}" "${DATA_DIR}"
[ -f "${ORDERS_DB}"  ] || : > "${ORDERS_DB}"
[ -f "${DRIVERS_DB}" ] || : > "${DRIVERS_DB}"
[ -f "${USERS_DB}"   ] || : > "${USERS_DB}"
[ -f "${SYS_LOG}"    ] || : > "${SYS_LOG}"

# ---------- 工具函数 ----------
pause(){ read -rp "按回车返回..." _; }
line(){ echo "----------------------------------------------------------------------------------------"; }
title(){ echo "----------------------------$1------------------------------"; }

now(){ date "+%Y-%m-%d %H:%M:%S"; }
log(){ echo "[$(now)] $*" >> "${SYS_LOG}"; }

# 订单号(自增)
next_order_id(){
    if [ -s "${ORDERS_DB}" ]; then
        awk -F'|' 'END{print $1+1}' "${ORDERS_DB}"
    else
        echo 1001
    fi
}

# ---------- 0. 全局登录主界面 ----------
main_menu(){
    while true; do
        clear
        title "欢迎使用网约车平台管理系统"
        echo "* 1、乘客身份登录系统 *"
        echo "* 2、司机身份登录系统 *"
        echo "* 3、管理员身份登录系统 *"
        echo "* 4、退出网约车管理系统 *"
        line
        read -rp "请选择[1-4]:" opt
        case "${opt}" in
            1) login_passenger; continue ;;
            2) login_driver;   continue ;;
            3) login_admin;    continue ;;
            4) echo "再见,感谢使用网约车平台!"; exit 0 ;;
            *) echo "输入有误,请重新选择!"; sleep 1 ;;
        esac
    done
}

# ---------- 1. 乘客端 ----------
login_passenger(){
    clear
    title "乘客身份登录"
    read -rp "请输入乘客账号(user1/user2/user3):" uname
    case "${uname}" in
        user1|user2|user3)
            log "乘客 ${uname} 登录成功"
            passenger_menu "${uname}"
            ;;
        *) echo "账号不存在或非乘客账号!"; sleep 1 ;;
    esac
}

passenger_menu(){
    local user="$1"
    while true; do
        clear
        title "欢迎使用网约车平台系统(乘客端)"
        echo "当前乘客:${user}"
        line
        echo "* 1、发布打车订单 *"
        echo "* 2、查看个人订单信息 *"
        echo "* 3、查看个人账号信息 *"
        echo "* 4、退出乘客系统 *"
        line
        read -rp "请选择[1-4]:" opt
        case "${opt}" in
            1) publish_order "${user}" ;;
            2) view_passenger_orders "${user}" ;;
            3) view_passenger_info "${user}" ;;
            4) log "乘客 ${user} 退出系统"; return ;;
            *) echo "输入有误!"; sleep 1 ;;
        esac
    done
}

publish_order(){
    local user="$1"
    echo "===== 发布打车订单 ====="
    read -rp "请输入出发地:" from
    read -rp "请输入目的地:" to
    read -rp "请输入联系电话:" phone
    local id; id=$(next_order_id)
    local ts; ts=$(now)
    # 状态: 0=待接单 1=已接单 2=已完成
    echo "${id}|${user}|${from}|${to}|${phone}|${ts}|0|未接单" >> "${ORDERS_DB}"
    log "乘客 ${user} 发布订单 ${id}(${from} -> ${to})"
    echo "订单发布成功!订单号:${id}"
    pause
}

view_passenger_orders(){
    local user="$1"
    echo "===== ${user} 的个人订单 ====="
    printf "%-8s %-10s %-12s %-12s %-13s %-20s %-6s\n" "订单号" "乘客" "出发地" "目的地" "电话" "发布时间" "状态"
    awk -F'|' -v u="${user}" '$2==u{printf "%-8s %-10s %-12s %-12s %-13s %-20s %-6s\n",$1,$2,$3,$4,$5,$6,$8}' "${ORDERS_DB}"
    local cnt; cnt=$(awk -F'|' -v u="${user}" '$2==u' "${ORDERS_DB}" | wc -l)
    echo "历史订单总数:${cnt}"
    pause
}

view_passenger_info(){
    local user="$1"
    local cnt; cnt=$(awk -F'|' -v u="${user}" '$2==u' "${ORDERS_DB}" | wc -l)
    echo "===== 个人账号信息 ====="
    echo "用户名:  ${user}"
    echo "用户身份:乘客用户"
    echo "所属用户组:passenger"
    echo "历史订单数量:${cnt}"
    pause
}

# ---------- 2. 司机端 ----------
login_driver(){
    clear
    title "司机身份登录"
    read -rp "请输入司机账号(driver1/driver2/driver3):" uname
    case "${uname}" in
        driver1|driver2|driver3)
            log "司机 ${uname} 登录成功"
            driver_menu "${uname}"
            ;;
        *) echo "账号不存在或非司机账号!"; sleep 1 ;;
    esac
}

driver_menu(){
    local user="$1"
    while true; do
        clear
        title "欢迎使用网约车平台系统(司机端)"
        echo "当前司机:${user}"
        line
        echo "* 1、查看待接单订单 *"
        echo "* 2、确认接单操作 *"
        echo "* 3、查看个人接单记录 *"
        echo "* 4、查看司机个人信息 *"
        echo "* 5、退出司机系统 *"
        line
        read -rp "请选择[1-5]:" opt
        case "${opt}" in
            1) show_pending_orders ;;
            2) accept_order "${user}" ;;
            3) show_driver_orders "${user}" ;;
            4) view_driver_info "${user}" ;;
            5) log "司机 ${user} 退出系统"; return ;;
            *) echo "输入有误!"; sleep 1 ;;
        esac
    done
}

show_pending_orders(){
    echo "===== 待接单订单 ====="
    printf "%-8s %-10s %-12s %-12s %-13s %-20s\n" "订单号" "乘客" "出发地" "目的地" "电话" "发布时间"
    awk -F'|' '$7==0' "${ORDERS_DB}" | while IFS='|' read -r id u f t p ts s st; do
        printf "%-8s %-10s %-12s %-12s %-13s %-20s\n" "${id}" "${u}" "${f}" "${t}" "${p}" "${ts}"
    done
    pause
}

accept_order(){
    local user="$1"
    read -rp "请输入要接的订单号:" oid
    if ! grep -q "^${oid}|" "${ORDERS_DB}"; then
        echo "订单号不存在!"; pause; return
    fi
    local st; st=$(awk -F'|' -v id="${oid}" '$1==id{print $7}' "${ORDERS_DB}")
    if [ "${st}" != "0" ]; then
        echo "该订单已被接/已完成,不能重复接单!"; pause; return
    fi
    # 更新订单状态
    awk -F'|' -v id="${oid}" -v drv="${user}" -v OFS='|' '
        $1==id{$7="1"; $8=drv; print; next}
        {print}
    ' "${ORDERS_DB}" > "${ORDERS_DB}.tmp" && mv "${ORDERS_DB}.tmp" "${ORDERS_DB}"
    log "司机 ${user} 接收订单 ${oid}"
    echo "接单成功!订单 ${oid} 已分配给 ${user}"
    pause
}

show_driver_orders(){
    local user="$1"
    echo "===== ${user} 的接单记录 ====="
    printf "%-8s %-10s %-12s %-12s %-20s %-10s\n" "订单号" "乘客" "出发地" "目的地" "发布时间" "状态"
    awk -F'|' -v u="${user}" '$8==u{printf "%-8s %-10s %-12s %-12s %-20s %-10s\n",$1,$2,$3,$4,$6,$7}' "${ORDERS_DB}"
    local cnt; cnt=$(awk -F'|' -v u="${user}" '$8==u' "${ORDERS_DB}" | wc -l)
    echo "个人接单总数:${cnt}"
    pause
}

view_driver_info(){
    local user="$1"
    local cnt; cnt=$(awk -F'|' -v u="${user}" '$8==u' "${ORDERS_DB}" | wc -l)
    echo "===== 司机个人信息 ====="
    echo "司机账号:  ${user}"
    echo "用户身份:  司机用户"
    echo "所属用户组:driver"
    echo "累计接单数:${cnt}"
    pause
}

# ---------- 3. 管理员端 ----------
login_admin(){
    clear
    title "管理员身份登录"
    read -rp "请输入管理员账号:" uname
    if [ "${uname}" != "admin" ]; then
        echo "管理员账号错误!"; sleep 1; return
    fi
    log "管理员 ${uname} 登录成功"
    admin_menu
}

admin_menu(){
    while true; do
        clear
        title "欢迎使用网约车平台系统(管理员端)"
        line
        echo "* 1、新增司机账号 *"
        echo "* 2、删除司机账号 *"
        echo "* 3、查看全部用户信息 *"
        echo "* 4、查看全部订单数据 *"
        echo "* 5、退出管理系统 *"
        line
        read -rp "请选择[1-5]:" opt
        case "${opt}" in
            1) add_driver ;;
            2) del_driver ;;
            3) list_all_users ;;
            4) list_all_orders ;;
            5) log "管理员 admin 退出系统"; return ;;
            *) echo "输入有误!"; sleep 1 ;;
        esac
    done
}

add_driver(){
    read -rp "请输入新司机账号(如 driver4):" newdrv
    if [ -z "${newdrv}" ]; then echo "账号不能为空!"; pause; return; fi
    if grep -q "^${newdrv}|" "${DRIVERS_DB}"; then
        echo "司机 ${newdrv} 已在司机池中!"; pause; return
    fi
    # 如果系统里没有该用户则创建(若非 root 提示并跳过)
    if ! id "${newdrv}" &>/dev/null; then
        if [ "$(id -u)" = "0" ]; then
            if getent group driver &>/dev/null; then
                useradd -m -g driver -s /bin/bash "${newdrv}" 2>/dev/null
            else
                useradd -m -s /bin/bash "${newdrv}" 2>/dev/null
            fi
            echo "已在系统中创建用户 ${newdrv}"
        else
            echo "系统无 ${newdrv} 用户,且当前非 root 无法自动创建"
        fi
    fi
    echo "${newdrv}|$(now)" >> "${DRIVERS_DB}"
    log "管理员新增司机 ${newdrv}"
    echo "新增司机 ${newdrv} 成功!"
    pause
}

del_driver(){
    read -rp "请输入要删除的司机账号:" ddrv
    if [ -z "${ddrv}" ]; then echo "账号不能为空!"; pause; return; fi
    if [ "${ddrv}" = "admin" ]; then
        echo "禁止删除管理员!"; pause; return
    fi
    if ! grep -q "^${ddrv}|" "${DRIVERS_DB}"; then
        echo "司机 ${ddrv} 不在司机池中!"; pause; return
    fi
    grep -v "^${ddrv}|" "${DRIVERS_DB}" > "${DRIVERS_DB}.tmp" 2>/dev/null || true
    mv "${DRIVERS_DB}.tmp" "${DRIVERS_DB}" 2>/dev/null
    # 如果该用户是本次动态新增的(非 driver1/2/3 系统预设),且当前是 root,则尝试删除系统用户
    if [ "${ddrv}" != "driver1" ] && [ "${ddrv}" != "driver2" ] && [ "${ddrv}" != "driver3" ]; then
        if [ "$(id -u)" = "0" ] && id "${ddrv}" &>/dev/null; then
            userdel -r "${ddrv}" 2>/dev/null
            echo "已从系统中删除用户 ${ddrv}"
        fi
    fi
    log "管理员删除司机 ${ddrv}"
    echo "删除司机 ${ddrv} 成功!"
    pause
}

list_all_users(){
    echo "===== 全部乘客 ====="
    echo "user1  user2  user3"
    echo
    echo "===== 全部司机 ====="
    {
        getent passwd | awk -F: '$1~/^driver[0-9]+$/{printf "%-12s\n",$1}'
        awk -F'|' 'NF>=2 && $1!="" && $1!~/^driver[0-9]+$/{printf "%-12s\n",$1}' "${DRIVERS_DB}"
    }
    pause
}

list_all_orders(){
    echo "===== 全部订单数据 ====="
    local total; total=$(wc -l < "${ORDERS_DB}")
    local pending; pending=$(awk -F'|' '$7==0' "${ORDERS_DB}" | wc -l)
    local done; done=$(awk -F'|' '$7==1' "${ORDERS_DB}" | wc -l)
    printf "%-8s %-10s %-12s %-12s %-13s %-20s %-10s\n" "订单号" "乘客" "出发地" "目的地" "电话" "发布时间" "司机/状态"
    awk -F'|' '{printf "%-8s %-10s %-12s %-12s %-13s %-20s %-10s\n",$1,$2,$3,$4,$5,$6,$8}' "${ORDERS_DB}"
    echo
    echo "订单总数:${total}    待接单:${pending}    已接单:${done}"
    pause
}

# ---------- 入口 ----------
main_menu
