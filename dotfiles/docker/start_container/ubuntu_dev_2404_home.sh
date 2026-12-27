#!/bin/bash
# 启动 2404 开发容器(宿主机 home 全量映射版)并自动 ssh 进入
#
# 用法: ./ubuntu_dev_2404_home.sh
#   启动中会问一次密码(只用于远程桌面登录,默认 Aa888888,直接回车=不改);
#   ssh 免密,回车后直接落在容器内的 shell 里
#
# 与 ubuntu_dev_2404.sh(项目目录版)的区别:
#   - 宿主机整个 ${HOME} -> 容器内 /home/ubuntu,同一份文件
#     (.ssh/.gitconfig/.vimrc/.zshrc 全部共用,容器内 git push 直接可用)
#   - 同时挂到容器内 /home/yuhao,dotfiles 里写死的 /home/yuhao 绝对路径直接生效
#
# 图形程序(kdiff3 / git mergetool / chrome):
#   - 脚本 ssh 进入的会话带 X11 转发(-Y),kdiff3 等窗口直接显示在宿主机屏幕上
#   - 或用远程桌面(RDP)进容器,在桌面里的终端跑
#   - 手动重连记得带 -Y: ssh -Y -p 12222 ubuntu@<宿主机IP>
#
# 注意: 宿主机 home 全部内容(含 .ssh 私钥、浏览器数据等)都对容器内程序可见,
#       容器里跑的 chrome 等联网程序也能读到,请只在可信环境使用。
#
# YCM: 编译产物 ycm_core*.so 在 home 里,不随镜像分发。换新机器(或 Python 大版本
# 变化)后在容器里重编译一次即可,libclang 归档已缓存,离线可编:
#   cd ~/.vim/plugged/youcompleteme && python3 install.py --clang-completer
set -euo pipefail

NAME=ubuntu-dev-2404
IMAGE=cpp_dev_2404:latest
DEV_PASS=${DEV_PASS:-}

# home 挂载会盖掉镜像里烤好的 /home/ubuntu/.xsession,在宿主机 home 补一份,
# 否则 xrdp 登录没有 xfce 桌面
if [ ! -e "${HOME}/.xsession" ]; then
    echo 'xfce4-session' > "${HOME}/.xsession"
    chmod 644 "${HOME}/.xsession"
fi

# 交互式设置容器内 ubuntu 密码(直接回车=保持当前密码;ssh 已免密,此密码只
# 用于远程桌面 xrdp 登录;也可用环境变量跳过交互: DEV_PASS='密码' ./...)
if [ -z "${DEV_PASS}" ] && [ -t 0 ]; then
    read -rsp "设置容器内 ubuntu 密码(用于远程桌面;直接回车=保持当前密码): " DEV_PASS || true
    echo
fi

docker rm -f ${NAME} 2>/dev/null || true

docker run \
    --security-opt seccomp=unconfined \
    --shm-size 2g \
    --name ${NAME} \
    -h cpp-dev-2404 \
    -p 13389:3389 \
    -p 12222:22 \
    -v /var/run/docker.sock:/var/run/docker.sock \
    -v ${HOME}:/home/ubuntu \
    -v ${HOME}:/home/yuhao \
    -idt ${IMAGE} /bin/sh

# 容器里没有 systemd,手动拉起 sshd 和 xrdp(镜像里已生成好 host key)
docker exec ${NAME} bash -c 'service ssh start; service xrdp start'

# 可选:用 DEV_PASS 重置 ubuntu 密码(镜像里的默认密码是公开的,建议每次用新密码)
if [ -n "${DEV_PASS}" ]; then
    printf 'ubuntu:%s' "${DEV_PASS}" | docker exec -i ${NAME} chpasswd
fi

# 免密 ssh:把宿主机默认公钥注入容器内 /etc/dev_authorized_keys
# (镜像里 sshd 的 AuthorizedKeysFile 已指向它;不碰 home,不影响宿主机 sshd)
PUB=""
for k in id_ed25519.pub id_ecdsa.pub id_rsa.pub; do
    [ -f "${HOME}/.ssh/${k}" ] && PUB=$(cat "${HOME}/.ssh/${k}") && break
done
if [ -n "${PUB}" ]; then
    docker exec ${NAME} bash -c "echo '${PUB}' > /etc/dev_authorized_keys && chmod 644 /etc/dev_authorized_keys"
fi

echo "容器 ${NAME} 已启动;宿主机 ${HOME} 已映射为容器内 /home/ubuntu 和 /home/yuhao"
echo "退出容器后,在宿主机重新进入(免密+图形转发): ssh -Y -p 12222 ubuntu@127.0.0.1"
echo "远程桌面: <宿主机IP>:13389 (用户 ubuntu,默认密码 Aa888888)"

# 自动 ssh 进入。-Y = X11 信任转发:宿主机有桌面时,容器里的图形程序
# (kdiff3/git mergetool/chrome)直接显示在宿主机屏幕上,无需远程桌面
exec ssh -Y -p 12222 -o StrictHostKeyChecking=accept-new ubuntu@127.0.0.1
