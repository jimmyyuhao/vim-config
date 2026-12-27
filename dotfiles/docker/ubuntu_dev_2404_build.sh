#!/bin/bash
# 构建 2404 C++ 开发镜像,并导出 tar.gz 拷去其他机器
#   导入方式: docker load -i cpp_dev_ubuntu_2404_docker_image_YYYYMMDD.tar.gz
# 依赖 BuildKit(docker 23+ 默认开启;老版本用环境变量 DOCKER_BUILDKIT=1 显式打开)
# apt 的下载缓存放在 build cache mount 里,多次构建之间复用,改一行不用全量重装
# 用法: 在 dotfiles/docker 目录下执行 ./ubuntu_dev_2404_build.sh
set -euo pipefail

current_date=$(date +%Y%m%d)
filename="cpp_dev_ubuntu_2404_docker_image_${current_date}"
image_name="cpp_dev_2404"

mkdir -p ~/myimage/docker

echo "== image building =="
DOCKER_BUILDKIT=1 docker build \
    -t ${image_name}:${current_date} \
    -t ${image_name}:latest \
    -f ./ubuntu_dev_2404.dockerfile \
    .

echo "== smoke test =="
docker run --rm ${image_name}:${current_date} \
    'echo gcc=$(gcc -dumpversion) cmake=$(cmake --version | head -1) go=$(go version | awk "{print \$3}") python3=$(python3 --version) java=$(java -version 2>&1 | head -1) tmux=$(tmux -V) firefox=$(firefox --version 2>/dev/null || echo 未安装) chrome=$(google-chrome --version 2>/dev/null || echo 未安装)'

echo "== image saving =="
docker save ${image_name}:${current_date} | gzip > ~/myimage/docker/${filename}.tar.gz
ls -lh ~/myimage/docker/${filename}.tar.gz

echo "== 完成 =="
echo "其他机器导入: docker load -i ${filename}.tar.gz"
echo "本机启动容器: ./start_container/ubuntu_dev_2404.sh"
