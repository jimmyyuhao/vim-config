#!/bin/bash
# 启动 2404 开发容器
#
# 用法: ./ubuntu_dev_2404.sh [项目目录]
#   项目目录默认 ~/project,映射到容器内相同绝对路径(容器内外路径一致,
#   gdb 调试、IDE、kdiff3 看到的路径都不变)。
#
# 访问方式:
#   ssh:      ssh -p 12222 ubuntu@<宿主机IP>
#   远程桌面: <宿主机IP>:13389 (RDP 协议,用户 ubuntu,进去是 xfce4)
#   命令行:   docker exec -it ubuntu-dev-2404 bash
#
# 项目里跑 git mergetool(kdiff3)/chrome 等图形程序:
#   在远程桌面里的终端,或 ssh -X 登录后的终端中执行
#
# 推荐:启动时用环境变量重置 ubuntu 密码(不进仓库、不进镜像):
#   DEV_PASS='新密码' ./ubuntu_dev_2404.sh
set -euo pipefail

NAME=ubuntu-dev-2404
IMAGE=cpp_dev_2404:latest
PROJECT_DIR=${1:-${HOME}/project}
DEV_PASS=${DEV_PASS:-}

if [ ! -d "${PROJECT_DIR}" ]; then
    echo "错误: 项目目录不存在: ${PROJECT_DIR}" >&2
    exit 1
fi
PROJECT_DIR=$(cd "${PROJECT_DIR}" && pwd)   # 转成绝对路径

docker rm -f ${NAME} 2>/dev/null || true

docker run \
    --security-opt seccomp=unconfined \
    --shm-size 2g \
    --name ${NAME} \
    -h cpp-dev-2404 \
    -p 13389:3389 \
    -p 12222:22 \
    -v /var/run/docker.sock:/var/run/docker.sock \
    -v ${HOME}/mytools:${HOME}/mytools \
    -v ${PROJECT_DIR}:${PROJECT_DIR} \
    -idt ${IMAGE} /bin/sh

# 容器里没有 systemd,手动拉起 sshd 和 xrdp(镜像里已生成好 host key)
# 注意: noble 的 xrdp init 脚本会自动带上 xrdp-sesman,不需要单独起
docker exec ${NAME} bash -c 'service ssh start; service xrdp start'

# 可选:用 DEV_PASS 重置 ubuntu 密码(镜像里的默认密码是公开的,建议每次用新密码)
if [ -n "${DEV_PASS}" ]; then
    printf 'ubuntu:%s' "${DEV_PASS}" | docker exec -i ${NAME} chpasswd
fi

echo "容器 ${NAME} 已启动"
echo "  项目目录:  ${PROJECT_DIR} -> 容器内相同路径"
if [ -n "${DEV_PASS}" ]; then
    echo "  ssh:       ssh -p 12222 ubuntu@<宿主机IP>   (密码=本次 DEV_PASS)"
else
    echo "  ssh:       ssh -p 12222 ubuntu@<宿主机IP>   (密码=镜像默认,建议用 DEV_PASS 重置)"
fi
echo "  远程桌面:  <宿主机IP>:13389 (用户 ubuntu)"
echo "  进入容器:  docker exec -it ${NAME} bash"
