#!/bin/bash
# 启动 2404 开发容器(宿主机 home 全量映射版)并自动 ssh 进入
#
# 用法: DEV_PASS='密码' ./ubuntu_dev_2404_home.sh
#
# 与 ubuntu_dev_2404.sh(项目目录版)的区别:
#   - 宿主机整个 ${HOME} -> 容器内 /home/ubuntu,同一份文件
#     (.ssh/.gitconfig/.vimrc/.zshrc 全部共用,容器内 git push 直接可用)
#   - 同时挂到容器内 /home/yuhao,dotfiles 里写死的 /home/yuhao 绝对路径直接生效
#   - 启动完成后自动 ssh 进入容器
#
# 访问方式:
#   ssh:      ssh -p 12222 ubuntu@<宿主机IP>
#   远程桌面: <宿主机IP>:13389 (RDP,用户 ubuntu,xfce4)
#
# 注意: 宿主机 home 全部内容(含 .ssh 私钥、浏览器数据等)都对容器内程序可见,
#       容器里跑的 chrome 等联网程序也能读到,请只在可信环境使用。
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

# home 挂载后,宿主机 ~/.ssh/authorized_keys 就是容器内的 authorized_keys。
# 把本机默认公钥放进去,脚本末尾的自动 ssh 才能免密登录(幂等,已存在则跳过)
KEYFILE=""
for k in id_ed25519.pub id_ecdsa.pub id_rsa.pub; do
    [ -f "${HOME}/.ssh/${k}" ] && KEYFILE="${HOME}/.ssh/${k}" && break
done
if [ -n "${KEYFILE}" ] && ! grep -qf "${KEYFILE}" "${HOME}/.ssh/authorized_keys" 2>/dev/null; then
    touch "${HOME}/.ssh/authorized_keys"
    cat "${KEYFILE}" >> "${HOME}/.ssh/authorized_keys"
    chmod 600 "${HOME}/.ssh/authorized_keys"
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

echo "容器 ${NAME} 已启动;宿主机 ${HOME} 已映射为容器内 /home/ubuntu 和 /home/yuhao"
echo "退出容器后,在宿主机重新进入: ssh -p 12222 ubuntu@127.0.0.1"
echo "远程桌面: <宿主机IP>:13389"

# 自动 ssh 进入(accept-new 自动接受首次 host key;密钥不通过时会提示输密码)
exec ssh -p 12222 -o StrictHostKeyChecking=accept-new ubuntu@127.0.0.1
