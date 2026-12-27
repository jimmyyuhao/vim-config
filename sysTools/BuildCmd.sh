#!/bin/bash
# ============================================================
# 宿主机桌面工具安装脚本
# 目标环境: Ubuntu 20.04 (focal) + GNOME 3.36 + X11
# 功能:
#   1. copyq  剪贴板管理器  快捷键 Ctrl+;      (copyq toggle 显隐主窗口)
#   2. rofi   窗口切换      快捷键 Ctrl+Alt+w  (rofi -show window)
#   3. rofi   程序启动      快捷键 Ctrl+Alt+s  (rofi -show drun)
# 用法: 可以直接跑, 也可以 sudo/pkexec 跑 (apt 那步需要 root),
#       脚本会把 gsettings 写到真实登录用户的 dconf 里, 不会写错对象
# 重复执行安全
# ============================================================
set -e

# ---------- 0. 识别真实登录用户 ----------
# gsettings/dconf 属于"当前登录桌面的用户"。以 root 跑时如果不处理,
# gsettings 会写到 root 的 dconf, 而且 root 没有 DISPLAY/D-Bus 会直接失败
# (2025-12-27 用 pkexec 跑时踩过这个坑)。区分三种来源:
#   直接跑            -> 自己
#   sudo  跑          -> $SUDO_USER
#   pkexec 跑         -> $PKEXEC_UID 反查用户名
if [ "$(id -u)" -ne 0 ]; then
  REAL_USER="$USER"
  USER_HOME="$HOME"
else
  REAL_USER="${SUDO_USER:-$(getent passwd "${PKEXEC_UID:-0}" | cut -d: -f1)}"
  USER_HOME=$(getent passwd "$REAL_USER" | cut -d: -f6)
  [ -n "$REAL_USER" ] && [ "$REAL_USER" != "root" ] || { echo "无法确定真实登录用户"; exit 1; }
fi
echo "桌面用户: $REAL_USER (home: $USER_HOME)"

# 以真实用户身份执行 gsettings:
#   root 身份下要切回该用户, 并指到它的会话总线 /run/user/<uid>/bus,
#   否则 dconf 提交会失败 (报 "无法在没有 X11 $DISPLAY 的情况下自动启动 D-Bus")
run_as_user() {
  if [ "$(id -u)" -eq 0 ]; then
    local uid; uid=$(id -u "$REAL_USER")
    sudo -u "$REAL_USER" env DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" gsettings "$@"
  else
    gsettings "$@"
  fi
}

# ---------- 1. apt 安装软件 ----------
# copyq: 剪贴板管理, universe 源里有 (focal 版本 3.10.0)
# rofi : 一个软件两种模式, 既当窗口切换器又当程序启动器, 不用装两套
if [ "$(id -u)" -eq 0 ]; then
  apt-get install -y copyq rofi
else
  sudo apt-get install -y copyq rofi
fi

# ---------- 2. GNOME 自定义快捷键 (gsettings, 只对桌面用户生效) ----------
# 注意: 最初想绑 c-w / c-s, 但全局快捷键会抢占应用内快捷键
#   c-w = 浏览器"关闭标签页", c-s = 所有软件的"保存", 会彻底失效
#   所以最终用 Ctrl+Alt+w / Ctrl+Alt+s
# <Primary> 就是 Ctrl; binding 写错不会报错, 只是不生效, 要用 gsettings get 验证
KB=org.gnome.settings-daemon.plugins.media-keys.custom-keybinding
BASE=/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom

# 先注册三条快捷键的路径 (bash 里 ${BASE}0 不能写成 $BASE0, 后者是另一个变量名)
run_as_user set org.gnome.settings-daemon.plugins.media-keys custom-keybindings \
  "['${BASE}0/', '${BASE}1/', '${BASE}2/']"

# Ctrl+; -> copyq toggle (显隐剪贴板历史窗口)
run_as_user set $KB:${BASE}0/ name    'CopyQ 剪贴板'
run_as_user set $KB:${BASE}0/ command 'copyq toggle'
run_as_user set $KB:${BASE}0/ binding '<Primary>semicolon'

# Ctrl+Alt+w -> rofi 窗口列表 (可搜索, 回车跳转到该窗口)
run_as_user set $KB:${BASE}1/ name    'rofi 窗口切换'
run_as_user set $KB:${BASE}1/ command 'rofi -show window'
run_as_user set $KB:${BASE}1/ binding '<Primary><Alt>w'

# Ctrl+Alt+s -> rofi 程序启动器 (输入应用名回车启动)
run_as_user set $KB:${BASE}2/ name    'rofi 程序启动'
run_as_user set $KB:${BASE}2/ command 'rofi -show drun'
run_as_user set $KB:${BASE}2/ binding '<Primary><Alt>s'

# ---------- 3. copyq 开机自启 (装到桌面用户家目录, 不是 root 的) ----------
# 必须: copyq 不后台运行就没有剪贴板历史, Ctrl+; 按了也是空的
# 图形界面手动方式: 系统设置 -> 开机自启, 或 cp /usr/share/applications/copyq.desktop ~/.config/autostart/
mkdir -p "$USER_HOME/.config/autostart"
cat > "$USER_HOME/.config/autostart/copyq.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=CopyQ
GenericName=Clipboard Manager
Comment=剪贴板管理器，登录时自动后台运行，记录剪贴板历史
Exec=copyq
Icon=copyq
Terminal=false
Categories=Utility;GTK;
Keywords=clipboard;剪贴板;
X-GNOME-Autostart-enabled=true
EOF
chown --reference="$USER_HOME/.config" "$USER_HOME/.config/autostart/copyq.desktop" 2>/dev/null || true

# ---------- 4. 验证 ----------
echo "==== 安装完成, 验证快捷键: ===="
for i in 0 1 2; do
  echo "custom$i: [$(run_as_user get $KB:${BASE}$i/ name)] [$(run_as_user get $KB:${BASE}$i/ command)] [$(run_as_user get $KB:${BASE}$i/ binding)]"
done
echo "验证软件: copyq=$(which copyq) rofi=$(which rofi)"
echo "首次使用: 手动跑一次 copyq 让它进后台 (之后登录会自启), 快捷键即时生效, 无需注销"
