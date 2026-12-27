FROM ubuntu:24.04

# 设置代理服务器的环境变量(公司内网构建时按需取消注释)
# ENV http_proxy=http://username:password@proxyserver.com.cn:portnum
# ENV https_proxy=https://username:password@proxyserver.com.cn:portnum
# ENV all_proxy=socks://username:password@proxyserver.com.cn:portnum
# ENV ftp_proxy=ftp://username:password@proxyserver.com.cn:portnum
# ENV no_proxy=10.*.*.*,localhost,127.0.0.0/8,::1,10.0.0.0/8,example.com.cn,example.intra,*example.intra,10.192.45.187,*.example.com.cn,.example.com.cn

ENV DEBIAN_FRONTEND=noninteractive
ENV TZ=Asia/Shanghai
ENV LANG=en_US.UTF-8

# 换阿里云镜像源
RUN sed -i 's/archive.ubuntu.com/mirrors.aliyun.com/' /etc/apt/sources.list.d/ubuntu.sources

# 删除 docker-clean(否则 apt 装完就清缓存,下面的 cache mount 就白挂了),并配置 apt 重试
RUN rm -f /etc/apt/apt.conf.d/docker-clean \
    && echo 'Acquire::Retries "3";' > /etc/apt/apt.conf.d/80-retries

# ---- 第 1 层:基础工具 + locale(极少变动,重复构建时直接命中缓存)----
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    apt-get update \
 && apt-get -y install \
        apt-utils dialog curl wget ca-certificates sudo net-tools iputils-ping \
        ssh sshfs flex bison gawk locales tzdata less unzip file rsync \
 && ln -fs /usr/share/zoneinfo/Asia/Shanghai /etc/localtime \
 && locale-gen en_US.UTF-8 zh_CN.UTF-8

# ---- 用户/权限(docker 组 GID 与宿主机对齐,便于共享 docker.sock)----
RUN groupadd docker --gid 113 \
 && echo 'ubuntu:Bspbsp.13579' | chpasswd \
 && gpasswd -a ubuntu docker \
 && gpasswd -a ubuntu sudo \
 && echo 'ubuntu ALL=(ALL:ALL) ALL' >> /etc/sudoers \
 && chown root:root /usr/bin/sudo \
 && chmod 4755 /usr/bin/sudo

# ---- 第 2 层:桌面 / 远程 xrdp(体积大头,变动少)----
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    apt-get update \
 && apt-get -y install \
        xserver-xorg-core xserver-xorg-input-all xorgxrdp xrdp \
        xfce4 xfce4-goodies xfdashboard xfdashboard-plugins

# ---- 第 3 层:字体 / 输入法 / 词典 ----
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    apt-get update \
 && apt-get -y install \
        fonts-inconsolata fcitx goldendict xvfb zh-autoconvert zhcon

# ---- 第 4 层:开发库(注意:不再用 libssl*/liborcus* 通配符,apt 会把它们当正则,装入不可控的包)----
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    apt-get update \
 && apt-get -y install \
        libssl-dev libssl-doc libgtk2.0-dev libfuse2 libltdl7 \
        libncurses6 libncurses-dev libevent-dev libxt-dev libpqxx-dev \
        libboost-all-dev liborcus-dev

# ---- 第 5 层:编译工具链与语言(gcc/clang/go/rust/java/node/ruby/python)----
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    apt-get update \
 && apt-get -y install \
        build-essential ninja-build cmake git pkg-config autogen expect man-db \
        clang gcc golang cargo rustc default-jre default-jdk maven gradle \
        npm python3 python3-venv python3-pip ruby-all-dev

# ---- 第 6 层:命令行开发工具 ----
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    apt-get update \
 && apt-get -y install \
        vim vim-gui-common tmux zsh universal-ctags global cppcheck doxygen \
        silversearcher-ag graphviz astyle kdiff3 cppman xsel xclip \
        linux-tools-generic

# ---- 第 7 层:浏览器 ----
# Chrome(内网无 Google 源时会警告跳过,不影响构建)
RUN set -ex; cd /tmp; \
    ( wget -q --timeout=60 --tries=2 https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb \
      && apt-get update \
      && apt-get -y install ./google-chrome-stable_current_amd64.deb \
      && rm -f google-chrome-stable_current_amd64.deb ) \
    || echo '!!!! Chrome 下载/安装失败(内网无 Google 源,需配代理),已跳过 !!!!'

# Firefox:24.04 的 firefox deb 只是 snap 壳,容器里装了也用不了,改装官方 tar 包
RUN set -ex; cd /tmp; \
    ( timeout 300 wget -q --timeout=60 --tries=2 -O firefox.tar.bz2 'https://download.mozilla.org/?product=firefox-latest&os=linux64&lang=zh-CN' \
      && tar -xjf firefox.tar.bz2 -C /opt \
      && ln -sf /opt/firefox/firefox /usr/local/bin/firefox \
      && printf '[Desktop Entry]\nType=Application\nName=Firefox\nExec=/opt/firefox/firefox\n' > /usr/share/applications/firefox.desktop \
      && rm -f firefox.tar.bz2 ) \
    || echo '!!!! Firefox 下载失败(需外网/代理),已跳过 !!!!'

# ---- 中文字体(桌面/浏览器/终端显示中文必需)----
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    apt-get update \
 && apt-get -y install fonts-noto-cjk

# ---- autojump(zshrc 里加载 autojump 插件,补上本体)----
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    apt-get update \
 && apt-get -y install autojump python3-dev

# ---- sshd 容器内直跑的前置准备(生成 host key;ssh 服务由启动脚本拉起)----
# AuthorizedKeysFile 指到容器内 /etc/dev_authorized_keys:启动脚本把宿主机公钥
# 注入这里实现免密 ssh,不碰用户 home,也不影响宿主机自己的 sshd
# sudo 免密:主 sudoers 里早期层追加的带密码规则在 @includedir 之后(最后匹配
# 生效会盖掉 sudoers.d),所以这里先删掉那行,再放 NOPASSWD 文件,visudo 全量校验
RUN mkdir -p /run/sshd \
 && ssh-keygen -A \
 && echo 'ubuntu:Aa888888' | chpasswd \
 && echo 'AuthorizedKeysFile /etc/dev_authorized_keys .ssh/authorized_keys' > /etc/ssh/sshd_config.d/99-dev.conf \
 && echo 'ubuntu ALL=(ALL:ALL) NOPASSWD: ALL' > /etc/sudoers.d/dev-nopasswd \
 && chmod 440 /etc/sudoers.d/dev-nopasswd \
 && sed -i '\|^ubuntu ALL=(ALL:ALL) ALL$|d' /etc/sudoers \
 && visudo -c

# ---- ubuntu 用户的 git 配置(git mergetool 用 kdiff3)----
USER ubuntu
RUN git config --global merge.tool kdiff3 \
 && git config --global --add safe.directory '*'
USER root

# ---- xrdp 会话与 ssh X11 转发配置 ----
RUN echo 'xfce4-session' > /home/ubuntu/.xsession \
 && chown ubuntu:ubuntu /home/ubuntu/.xsession \
 && sed -i 's/^#\s*X11UseLocalhost yes/X11UseLocalhost no/' /etc/ssh/sshd_config

ENTRYPOINT ["/bin/bash", "-l", "-c"]
